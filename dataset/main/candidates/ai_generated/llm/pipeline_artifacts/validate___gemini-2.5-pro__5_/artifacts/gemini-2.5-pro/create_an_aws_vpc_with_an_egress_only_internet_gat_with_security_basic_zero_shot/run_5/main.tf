terraform {
  required_version = ">= 1.0"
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
  name   = "secure-egress-vpc"
  region = "us-east-1"
  tags = {
    Terraform   = "true"
    Environment = "production"
    Project     = "secure-egress-vpc"
  }
}

# Creates a VPC with both IPv4 and IPv6 CIDR blocks.
# IPv6 is required for an Egress-Only Internet Gateway.
resource "aws_vpc" "main" {
  cidr_block                       = "10.0.0.0/16"
  assign_generated_ipv6_cidr_block = true
  enable_dns_support               = true
  enable_dns_hostnames             = true

  tags = merge(
    local.tags,
    {
      Name = "${local.name}"
    }
  )
}

# Creates a private subnet. Resources in this subnet will not have public IPs.
# This subnet is configured to route outbound IPv6 traffic through the Egress-Only Internet Gateway.
resource "aws_subnet" "private" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.0/24"
  ipv6_cidr_block         = cidrsubnet(aws_vpc.main.ipv6_cidr_block, 8, 1)
  availability_zone       = "${local.region}a"
  map_public_ip_on_launch = false # Security: Ensure instances are not publicly accessible by default.

  tags = merge(
    local.tags,
    {
      Name = "${local.name}-private-subnet"
    }
  )
}

# Egress-Only Internet Gateway allows outbound-only communication over IPv6 from instances in your VPC.
# This is a key security feature to prevent unsolicited inbound connections from the internet over IPv6.
resource "aws_egress_only_internet_gateway" "egress_only" {
  vpc_id = aws_vpc.main.id

  tags = merge(
    local.tags,
    {
      Name = "${local.name}-eoigw"
    }
  )
}

# Route table for the private subnet.
resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  tags = merge(
    local.tags,
    {
      Name = "${local.name}-private-rt"
    }
  )
}

# Route for outbound IPv6 traffic to the Egress-Only Internet Gateway.
# This provides internet access without exposing instances to inbound IPv6 connections.
resource "aws_route" "egress_only_ipv6" {
  route_table_id              = aws_route_table.private.id
  destination_ipv6_cidr_block = "::/0" # All IPv6 traffic
  egress_only_gateway_id      = aws_egress_only_internet_gateway.egress_only.id
}

# Associate the private route table with the private subnet.
resource "aws_route_table_association" "private" {
  subnet_id      = aws_subnet.private.id
  route_table_id = aws_route_table.private.id
}

# Security: Manage the default security group to enforce a deny-all-ingress policy.
# Egress is allowed to support necessary outbound connections (e.g., updates, API calls).
resource "aws_default_security_group" "default" {
  vpc_id = aws_vpc.main.id

  # Security: No ingress rules by default, enforcing a deny-all posture.
  # Add specific ingress rules for application security groups as needed.
  ingress = []

  # Security: Allow all outbound traffic. This can be further restricted if needed.
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    ipv6_cidr_blocks = ["::/0"]
  }

  tags = merge(
    local.tags,
    {
      Name = "${local.name}-default-sg"
    }
  )
}

#
# Logging and Monitoring Resources
#

# CloudWatch Log Group for storing VPC Flow Logs.
# Retention is set to retain logs for compliance and security analysis.
resource "aws_cloudwatch_log_group" "flow_logs" {
  name              = "/aws/vpc/${local.name}-flow-logs"
  retention_in_days = 90 # Security: Set a log retention period for auditing.

  tags = merge(
    local.tags,
    {
      Name = "${local.name}-flow-logs-cw-group"
    }
  )
}

# IAM Role that allows the VPC Flow Logs service to write to CloudWatch Logs.
data "aws_iam_policy_document" "flow_logs_assume_role" {
  statement {
    principals {
      type        = "Service"
      identifiers = ["vpc-flow-logs.amazonaws.com"]
    }
    actions = ["sts:AssumeRole"]
  }
}

resource "aws_iam_role" "flow_logs" {
  name               = "${local.name}-flow-logs-role"
  assume_role_policy = data.aws_iam_policy_document.flow_logs_assume_role.json
  tags = merge(
    local.tags,
    {
      Name = "${local.name}-flow-logs-role"
    }
  )
}

# IAM Policy that grants the necessary permissions for the role.
# This policy follows the principle of least privilege.
data "aws_iam_policy_document" "flow_logs_policy" {
  statement {
    effect = "Allow"
    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogGroups",
      "logs:DescribeLogStreams"
    ]
    resources = [aws_cloudwatch_log_group.flow_logs.arn]
  }
}

resource "aws_iam_role_policy" "flow_logs" {
  name   = "${local.name}-flow-logs-policy"
  role   = aws_iam_role.flow_logs.id
  policy = data.aws_iam_policy_document.flow_logs_policy.json
}

# VPC Flow Log resource to capture all IP traffic (accepted and rejected) for security monitoring.
resource "aws_flow_log" "main" {
  iam_role_arn    = aws_iam_role.flow_logs.arn
  log_destination = aws_cloudwatch_log_group.flow_logs.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.main.id

  tags = merge(
    local.tags,
    {
      Name = "${local.name}-vpc-flow-log"
    }
  )
}
