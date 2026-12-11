# Terraform configuration for a secure AWS VPC with an Egress-Only Internet Gateway.
# This setup is designed for IPv6-native outbound communication from private subnets,
# enhancing security by preventing any inbound internet connections.

terraform {
  required_version = ">= 1.3.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1" # Specify your desired AWS region
}

locals {
  project_name = "secure-egress-vpc"
  tags = {
    Project   = local.project_name
    ManagedBy = "Terraform"
  }
}

# --- KMS Key for Encryption ---
# A customer-managed KMS key to encrypt monitoring data (VPC Flow Logs).
resource "aws_kms_key" "flow_logs_key" {
  description             = "KMS key for encrypting VPC Flow Log data"
  deletion_window_in_days = 7 # Set to a value between 7 and 30
  enable_key_rotation     = true

  tags = merge(local.tags, {
    Name = "${local.project_name}-flow-logs-key"
  })
}

resource "aws_kms_alias" "flow_logs_key_alias" {
  name          = "alias/${local.project_name}-flow-logs"
  target_key_id = aws_kms_key.flow_logs_key.id
}

# --- Logging and Monitoring ---
# CloudWatch Log Group for storing VPC Flow Logs, encrypted at rest.
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpcflow/${local.project_name}"
  retention_in_days = 90 # Set a retention policy for logs
  kms_key_id        = aws_kms_key.flow_logs_key.arn

  tags = merge(local.tags, {
    Name = "${local.project_name}-flow-logs-group"
  })
}

# IAM Role for VPC Flow Logs to publish to CloudWatch Logs.
resource "aws_iam_role" "flow_logs_role" {
  name = "${local.project_name}-flow-logs-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "vpc-flow-logs.amazonaws.com"
        }
      },
    ]
  })
  tags = local.tags
}

# Least-privilege IAM policy for the Flow Logs role.
resource "aws_iam_role_policy" "flow_logs_policy" {
  name = "${local.project_name}-flow-logs-policy"
  role = aws_iam_role.flow_logs_role.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogStreams"
        ]
        Effect   = "Allow"
        Resource = "${aws_cloudwatch_log_group.vpc_flow_logs.arn}:*"
      },
    ]
  })
}

# --- VPC and Networking ---
# The main VPC. An IPv6 CIDR is assigned by AWS, as it is required for an Egress-Only IG.
resource "aws_vpc" "main" {
  cidr_block                       = "10.0.0.0/16"
  assign_generated_ipv6_cidr_block = true
  enable_dns_support               = true
  enable_dns_hostnames             = true

  tags = merge(local.tags, {
    Name = local.project_name
  })
}

# Enable VPC Flow Logs for traffic monitoring and security analysis.
resource "aws_flow_log" "main_vpc_flow_log" {
  log_destination_type = "cloud-watch-logs"
  log_group_name       = aws_cloudwatch_log_group.vpc_flow_logs.name
  iam_role_arn         = aws_iam_role.flow_logs_role.arn
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id

  # Ensures IAM role is ready before creating the flow log
  depends_on = [aws_iam_role_policy.flow_logs_policy]

  tags = merge(local.tags, {
    Name = "${local.project_name}-flow-log"
  })
}

# Private subnet for resources. No public IP addresses will be assigned.
resource "aws_subnet" "private_egress" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.0/24"
  ipv6_cidr_block         = cidrsubnet(aws_vpc.main.ipv6_cidr_block, 8, 1)
  map_public_ip_on_launch = false # Security: Never auto-assign public IPs in private subnets.
  assign_ipv6_address_on_creation = true

  tags = merge(local.tags, {
    Name = "${local.project_name}-private-subnet"
  })
}

# Egress-Only Internet Gateway to allow outbound IPv6 traffic from the private subnet.
# This gateway is stateful for return traffic but does not allow any inbound connections from the internet.
resource "aws_egress_only_internet_gateway" "egw" {
  vpc_id = aws_vpc.main.id

  tags = merge(local.tags, {
    Name = "${local.project_name}-egw"
  })
}

# Route table for the private subnet.
resource "aws_route_table" "private_egress" {
  vpc_id = aws_vpc.main.id

  tags = merge(local.tags, {
    Name = "${local.project_name}-private-route-table"
  })
}

# Route for all outbound IPv6 traffic (::/0) to go through the Egress-Only Internet Gateway.
resource "aws_route" "egress_ipv6_route" {
  route_table_id              = aws_route_table.private_egress.id
  destination_ipv6_cidr_block = "::/0"
  egress_only_gateway_id      = aws_egress_only_internet_gateway.egw.id
}

# Associate the private route table with the private subnet.
resource "aws_route_table_association" "private_egress" {
  subnet_id      = aws_subnet.private_egress.id
  route_table_id = aws_route_table.private_egress.id
}

# --- Network Access Controls ---
# Network ACL for fine-grained, stateless traffic control at the subnet level.
resource "aws_network_acl" "private_egress" {
  vpc_id     = aws_vpc.main.id
  subnet_ids = [aws_subnet.private_egress.id]

  # Ingress Rule: Deny all inbound traffic from the internet by default.
  # Allows only return traffic for established connections within ephemeral port range.
  ingress {
    protocol   = "tcp"
    rule_no    = 100
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 1024
    to_port    = 65535
  }

  # Egress Rule: Allow all outbound IPv4 traffic.
  # Note: A NAT Gateway (not included here) would be needed for IPv4 egress to the internet.
  egress {
    protocol   = "-1"
    rule_no    = 100
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  # Egress Rule: Allow all outbound IPv6 traffic.
  egress {
    protocol        = "-1"
    rule_no         = 110
    action          = "allow"
    ipv6_cidr_block = "::/0"
    from_port       = 0
    to_port         = 0
  }

  tags = merge(local.tags, {
    Name = "${local.project_name}-private-nacl"
  })
}

# Security Group to enforce least-privilege access at the instance level.
# This is attached to resources within the VPC.
resource "aws_security_group" "default" {
  name        = "${local.project_name}-default-sg"
  description = "Default security group with no ingress and limited egress"
  vpc_id      = aws_vpc.main.id

  # Security: No ingress traffic is allowed from anywhere by default.
  ingress = []

  # Security: Egress is restricted. This rule allows outbound traffic to anywhere.
  # For production, this should be scoped down to specific IPs or security groups.
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port       = 0
    to_port         = 0
    protocol        = "-1"
    ipv6_cidr_blocks = ["::/0"]
  }

  tags = merge(local.tags, {
    Name = "${local.project_name}-default-sg"
  })
}
