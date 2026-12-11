terraform {
  required_version = ">= 1.0.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

# VPC with DNS support enabled for secure service discovery
resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name        = "main-vpc"
    Environment = "production"
    ManagedBy   = "terraform"
  }
}

# VPC Flow Logs for network traffic monitoring and security analysis
resource "aws_flow_log" "vpc_flow_log" {
  iam_role_arn    = aws_iam_role.flow_log_role.arn
  log_destination = aws_cloudwatch_log_group.flow_log_group.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.main.id

  tags = {
    Name        = "vpc-flow-log"
    Environment = "production"
    ManagedBy   = "terraform"
  }
}

# CloudWatch Log Group for VPC Flow Logs with encryption and retention
resource "aws_cloudwatch_log_group" "flow_log_group" {
  name              = "/aws/vpc/flow-logs/main-vpc"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.flow_logs_key.arn

  tags = {
    Name        = "vpc-flow-logs"
    Environment = "production"
    ManagedBy   = "terraform"
  }
}

# KMS key for encrypting CloudWatch Logs
resource "aws_kms_key" "flow_logs_key" {
  description             = "KMS key for VPC Flow Logs encryption"
  deletion_window_in_days = 30
  enable_key_rotation     = true

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "Enable IAM User Permissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      },
      {
        Sid    = "Allow CloudWatch Logs"
        Effect = "Allow"
        Principal = {
          Service = "logs.${data.aws_region.current.name}.amazonaws.com"
        }
        Action = [
          "kms:Encrypt*",
          "kms:Decrypt*",
          "kms:ReEncrypt*",
          "kms:GenerateDataKey*",
          "kms:Describe*"
        ]
        Resource = "*"
        Condition = {
          ArnLike = {
            "kms:EncryptionContext:aws:logs:arn" = "arn:aws:logs:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:*"
          }
        }
      }
    ]
  })

  tags = {
    Name        = "flow-logs-kms-key"
    Environment = "production"
    ManagedBy   = "terraform"
  }
}

resource "aws_kms_alias" "flow_logs_key_alias" {
  name          = "alias/flow-logs-key"
  target_key_id = aws_kms_key.flow_logs_key.key_id
}

# IAM Role for VPC Flow Logs
resource "aws_iam_role" "flow_log_role" {
  name = "vpc-flow-log-role"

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

  tags = {
    Name        = "vpc-flow-log-role"
    Environment = "production"
    ManagedBy   = "terraform"
  }
}

resource "aws_iam_role_policy" "flow_log_policy" {
  name = "vpc-flow-log-policy"
  role = aws_iam_role.flow_log_role.id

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
        Resource = "${aws_cloudwatch_log_group.flow_log_group.arn}:*"
      }
    ]
  })
}

# Network ACL with specific ingress and egress rules
# Security Note: Rules are restricted to specific CIDR ranges and ports as requested
resource "aws_network_acl" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name        = "main-nacl"
    Environment = "production"
    ManagedBy   = "terraform"
  }
}

# Ingress rule: Allow TCP traffic from 10.3.0.0/18 on port 80
resource "aws_network_acl_rule" "ingress_http" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "10.3.0.0/18"
  from_port      = 80
  to_port        = 80
}

# Ingress rule: Allow return traffic for established connections (ephemeral ports)
# Security Note: Required for TCP handshake completion
resource "aws_network_acl_rule" "ingress_ephemeral" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 110
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "10.3.0.0/18"
  from_port      = 1024
  to_port        = 65535
}

# Egress rule: Allow TCP traffic to 10.3.0.0/18 on port 443 (HTTPS)
# Security Note: Using HTTPS (443) for secure encrypted communication
resource "aws_network_acl_rule" "egress_https" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "10.3.0.0/18"
  from_port      = 443
  to_port        = 443
}

# Egress rule: Allow return traffic for established connections (ephemeral ports)
# Security Note: Required for TCP handshake completion
resource "aws_network_acl_rule" "egress_ephemeral" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 110
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "10.3.0.0/18"
  from_port      = 1024
  to_port        = 65535
}

# Explicit deny rules for all other traffic (defense in depth)
resource "aws_network_acl_rule" "ingress_deny_all" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 32766
  egress         = false
  protocol       = "-1"
  rule_action    = "deny"
  cidr_block     = "0.0.0.0/0"
}

resource "aws_network_acl_rule" "egress_deny_all" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 32766
  egress         = true
  protocol       = "-1"
  rule_action    = "deny"
  cidr_block     = "0.0.0.0/0"
}

# Data sources for dynamic account and region information
data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# Outputs for reference
output "vpc_id" {
  description = "The ID of the VPC"
  value       = aws_vpc.main.id
}

output "vpc_cidr_block" {
  description = "The CIDR block of the VPC"
  value       = aws_vpc.main.cidr_block
}

output "network_acl_id" {
  description = "The ID of the Network ACL"
  value       = aws_network_acl.main.id
}

output "flow_log_id" {
  description = "The ID of the VPC Flow Log"
  value       = aws_flow_log.vpc_flow_log.id
}
