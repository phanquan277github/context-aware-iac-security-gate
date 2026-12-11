terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

# --- Variables ---

variable "aws_region" {
  description = "AWS region for the resources."
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "The deployment environment name (e.g., 'dev', 'prod')."
  type        = string
  default     = "dev"
}

variable "vpc_cidr" {
  description = "The CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "private_subnet_cidr" {
  description = "The CIDR block for the private subnet."
  type        = string
  default     = "10.0.1.0/24"
}

variable "internal_cidr" {
  description = "CIDR block of the internal network for NACL ingress rules."
  type        = string
  default     = "10.0.0.0/16"
}

variable "common_tags" {
  description = "A map of tags to apply to all resources."
  type        = map(string)
  default = {
    Terraform   = "true"
    Environment = "dev"
  }
}

# --- VPC and Subnet ---

resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-main-vpc"
    }
  )
}

resource "aws_subnet" "private" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = var.private_subnet_cidr
  availability_zone = "${var.aws_region}a"

  # Security Control: Prevent public IP assignment to instances in this subnet.
  map_public_ip_on_launch = false

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-private-subnet"
    }
  )
}

# --- Network ACL ---

resource "aws_network_acl" "main" {
  vpc_id = aws_vpc.main.id

  # Security Control: The default NACL is deny-all. Explicit rules are defined below.
  # The default rules (100 and *) are overridden by the more specific rules.

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-main-nacl"
    }
  )
}

resource "aws_network_acl_association" "private" {
  network_acl_id = aws_network_acl.main.id
  subnet_id      = aws_subnet.private.id
}

# Security Control: Ingress traffic is restricted to known sources and necessary ports.
resource "aws_network_acl_rule" "allow_internal_ingress" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = var.internal_cidr
  from_port      = 443
  to_port        = 443
}

# Security Control: Egress traffic is restricted to necessary destinations and ports.
resource "aws_network_acl_rule" "allow_https_egress" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0" # Allows outbound connections for updates/patches
  from_port      = 443
  to_port        = 443
}

# Security Control: Allow return traffic for outbound requests on ephemeral ports.
resource "aws_network_acl_rule" "allow_ephemeral_ingress" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 110
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 1024
  to_port        = 65535
}

# --- VPC Flow Logging ---

# Security Control: Encrypt VPC flow logs at rest using a customer-managed KMS key.
resource "aws_kms_key" "flow_logs_key" {
  description             = "KMS key for encrypting VPC Flow Logs"
  deletion_window_in_days = 7
  enable_key_rotation     = true

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-flow-logs-key"
    }
  )
}

# Security Control: Centralized logging of all VPC traffic to CloudWatch.
resource "aws_cloudwatch_log_group" "flow_logs" {
  name              = "/aws/vpc/${var.environment}-flow-logs"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.flow_logs_key.arn

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-flow-logs-group"
    }
  )
}

# Security Control: Least-privilege IAM role for the VPC Flow Logs service.
resource "aws_iam_role" "flow_logs" {
  name = "${var.environment}-flow-logs-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "vpc-flow-logs.amazonaws.com"
        }
      }
    ]
  })

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-flow-logs-role"
    }
  )
}

# Security Control: Least-privilege IAM policy specifying only required actions.
resource "aws_iam_role_policy" "flow_logs" {
  name = "${var.environment}-flow-logs-policy"
  role = aws_iam_role.flow_logs.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogGroups",
          "logs:DescribeLogStreams"
        ]
        Effect   = "Allow"
        Resource = aws_cloudwatch_log_group.flow_logs.arn
      }
    ]
  })
}

# Security Control: Enable VPC Flow Logs for all traffic (accepted and rejected).
resource "aws_flow_log" "main" {
  iam_role_arn    = aws_iam_role.flow_logs.arn
  log_destination = aws_cloudwatch_log_group.flow_logs.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.main.id

  # Use default format for compatibility, can be customized for more fields.
  log_format = "$${version} $${account-id} $${interface-id} $${srcaddr} $${dstaddr} $${srcport} $${dstport} $${protocol} $${packets} $${bytes} $${start} $${end} $${action} $${log-status}"

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-vpc-flow-log"
    }
  )

  depends_on = [aws_iam_role_policy.flow_logs]
}
