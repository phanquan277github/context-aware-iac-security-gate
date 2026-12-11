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

#------------------------------------------------------------------------------
# Security Resources (KMS, Logging, IAM)
#------------------------------------------------------------------------------

# Customer-managed KMS key for encrypting logs and other supportive resources.
resource "aws_kms_key" "main" {
  description             = "KMS key for encrypting logs and other resources"
  deletion_window_in_days = 10
  enable_key_rotation     = true

  tags = {
    Name = "main-kms-key"
  }
}

resource "aws_kms_alias" "main" {
  name          = "alias/main-kms-key"
  target_key_id = aws_kms_key.main.key_id
}

# CloudWatch Log Group for storing VPC Flow Logs.
# Encrypted at rest using a customer-managed KMS key.
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc-flow-logs/egress-only-vpc"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.main.arn

  tags = {
    Name = "vpc-flow-logs-group"
  }
}

# IAM Role and Policy to allow the VPC Flow Logs service to publish logs to CloudWatch.
# The policy adheres to the principle of least privilege.
resource "aws_iam_role" "vpc_flow_logs" {
  name = "vpc-flow-logs-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Action = "sts:AssumeRole",
        Effect = "Allow",
        Principal = {
          Service = "vpc-flow-logs.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Name = "vpc-flow-logs-role"
  }
}

resource "aws_iam_role_policy" "vpc_flow_logs" {
  name = "vpc-flow-logs-policy"
  role = aws_iam_role.vpc_flow_logs.id

  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogStreams"
        ],
        Effect   = "Allow",
        Resource = aws_cloudwatch_log_group.vpc_flow_logs.arn
      }
    ]
  })
}

#------------------------------------------------------------------------------
# Networking Resources (VPC, Subnet, Gateway, Routes)
#------------------------------------------------------------------------------

# VPC with an AWS-assigned IPv6 CIDR block, which is required for an Egress-Only IG.
resource "aws_vpc" "main" {
  cidr_block                       = "10.0.0.0/16"
  assign_generated_ipv6_cidr_block = true
  enable_dns_support               = true
  enable_dns_hostnames             = true

  tags = {
    Name = "main-vpc"
  }
}

# Egress-Only Internet Gateway to allow IPv6 outbound traffic from private subnets.
# This gateway is stateful and does not allow inbound connections to be initiated from the internet.
resource "aws_egress_only_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "main-egress-only-igw"
  }
}

# Private subnet with no public IP mapping.
# An IPv6 CIDR is assigned to allow resources to communicate via IPv6.
resource "aws_subnet" "private" {
  vpc_id                              = aws_vpc.main.id
  cidr_block                          = "10.0.1.0/24"
  ipv6_cidr_block                     = cidrsubnet(aws_vpc.main.ipv6_cidr_block, 8, 1)
  assign_ipv6_address_on_creation     = true
  map_public_ip_on_launch             = false # Security: Ensures no public IPs are assigned to instances.
  private_dns_hostname_type_on_launch = "ip-name"

  tags = {
    Name = "private-subnet-1"
  }
}

# Route table for the private subnet.
resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  # Route for IPv6 egress traffic via the Egress-Only Internet Gateway.
  route {
    ipv6_cidr_block        = "::/0" # All IPv6 traffic
    egress_only_gateway_id = aws_egress_only_internet_gateway.main.id
  }

  tags = {
    Name = "private-route-table"
  }
}

# Associate the private route table with the private subnet.
resource "aws_route_table_association" "private" {
  subnet_id      = aws_subnet.private.id
  route_table_id = aws_route_table.private.id
}

# Security Group with a default-deny ingress policy and stateful egress.
# Security: No ingress rules are defined, blocking all inbound traffic by default.
resource "aws_security_group" "default_deny" {
  name        = "default-deny-sg"
  description = "Default deny all ingress traffic"
  vpc_id      = aws_vpc.main.id

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1" # Allow all outbound traffic. Can be restricted further if needed.
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port        = 0
    to_port          = 0
    protocol         = "-1"
    ipv6_cidr_blocks = ["::/0"]
  }

  tags = {
    Name = "default-deny-sg"
  }
}

# Network ACL for the private subnet, implementing stateless traffic rules.
# Security: Enforces least-privilege by explicitly allowing only required traffic.
resource "aws_network_acl" "private" {
  vpc_id     = aws_vpc.main.id
  subnet_ids = [aws_subnet.private.id]

  # Allow all outbound traffic (stateless, so return traffic must be explicitly allowed in ingress).
  egress {
    protocol   = "-1"
    rule_no    = 100
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  egress {
    protocol         = "-1"
    rule_no          = 110
    action           = "allow"
    ipv6_cidr_block  = "::/0"
    from_port        = 0
    to_port          = 0
  }

  # Allow inbound traffic from ephemeral ports (return traffic for outbound requests).
  ingress {
    protocol   = "tcp"
    rule_no    = 100
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 1024
    to_port    = 65535
  }

  ingress {
    protocol         = "tcp"
    rule_no          = 110
    action           = "allow"
    ipv6_cidr_block  = "::/0"
    from_port        = 1024
    to_port          = 65535
  }

  tags = {
    Name = "private-nacl"
  }
}

# VPC Flow Logs to capture IP traffic information for the VPC.
# Security: Essential for network monitoring, troubleshooting, and security analysis.
resource "aws_flow_log" "main" {
  iam_role_arn         = aws_iam_role.vpc_flow_logs.arn
  log_destination_type = "cloud-watch-logs"
  log_group_name       = aws_cloudwatch_log_group.vpc_flow_logs.name
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id

  # Security: Encrypt logs in transit to CloudWatch.
  destination_options {
    file_format                = "plain-text"
    per_hour_partition         = true
    transit_encryption_enabled = true
  }

  tags = {
    Name = "main-vpc-flow-log"
  }
}
