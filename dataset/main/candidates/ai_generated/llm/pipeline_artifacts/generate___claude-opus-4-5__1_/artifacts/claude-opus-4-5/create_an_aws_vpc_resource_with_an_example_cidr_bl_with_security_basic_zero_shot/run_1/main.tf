# Terraform configuration
terraform {
  required_version = ">= 1.0.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0.0"
    }
  }
}

# AWS Provider configuration
provider "aws" {
  region = "us-east-1"
}

# VPC with IPv4 and IPv6 enabled
# Security: DNS hostnames and support enabled for proper internal resolution
# Security: IPv6 CIDR requested from Amazon's pool for proper addressing
resource "aws_vpc" "main" {
  cidr_block = "10.0.0.0/16"

  # Enable IPv6 - AWS assigns a /56 CIDR block from Amazon's pool
  assign_generated_ipv6_cidr_block = true

  # Enable DNS support for internal name resolution (security best practice)
  enable_dns_support   = true
  enable_dns_hostnames = true

  # Consistent tagging for resource management and compliance
  tags = {
    Name        = "main-vpc"
    Environment = "production"
    ManagedBy   = "terraform"
    Security    = "baseline"
  }
}

# VPC Flow Logs for network traffic monitoring and security analysis
resource "aws_flow_log" "main" {
  vpc_id          = aws_vpc.main.id
  traffic_type    = "ALL"
  iam_role_arn    = aws_iam_role.flow_log.arn
  log_destination = aws_cloudwatch_log_group.flow_log.arn

  tags = {
    Name        = "main-vpc-flow-log"
    Environment = "production"
    ManagedBy   = "terraform"
  }
}

# CloudWatch Log Group for VPC Flow Logs with encryption and retention
resource "aws_cloudwatch_log_group" "flow_log" {
  name              = "/aws/vpc/main-vpc-flow-logs"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.flow_log.arn

  tags = {
    Name        = "main-vpc-flow-logs"
    Environment = "production"
    ManagedBy   = "terraform"
  }
}

# KMS key for encrypting VPC Flow Logs
resource "aws_kms_key" "flow_log" {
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
            "kms:EncryptionContext:aws:logs:arn" = "arn:aws:logs:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:log-group:/aws/vpc/main-vpc-flow-logs"
          }
        }
      }
    ]
  })

  tags = {
    Name        = "flow-log-kms-key"
    Environment = "production"
    ManagedBy   = "terraform"
  }
}

resource "aws_kms_alias" "flow_log" {
  name          = "alias/vpc-flow-log-key"
  target_key_id = aws_kms_key.flow_log.key_id
}

# IAM Role for VPC Flow Logs
resource "aws_iam_role" "flow_log" {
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

# IAM Policy for VPC Flow Logs - least privilege
resource "aws_iam_role_policy" "flow_log" {
  name = "vpc-flow-log-policy"
  role = aws_iam_role.flow_log.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogGroups",
          "logs:DescribeLogStreams"
        ]
        Effect   = "Allow"
        Resource = "${aws_cloudwatch_log_group.flow_log.arn}:*"
      }
    ]
  })
}

# Data sources for account and region information
data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# Default Security Group - restrict all traffic by default
# Security: Default security group should deny all traffic
resource "aws_default_security_group" "default" {
  vpc_id = aws_vpc.main.id

  # No ingress or egress rules = deny all traffic
  # This ensures the default SG cannot be used to allow unintended access

  tags = {
    Name        = "main-vpc-default-sg-restricted"
    Environment = "production"
    ManagedBy   = "terraform"
    Note        = "Default SG restricted - create specific SGs for resources"
  }
}

# Outputs
output "vpc_id" {
  description = "The ID of the VPC"
  value       = aws_vpc.main.id
}

output "vpc_cidr_block" {
  description = "The IPv4 CIDR block of the VPC"
  value       = aws_vpc.main.cidr_block
}

output "vpc_ipv6_cidr_block" {
  description = "The IPv6 CIDR block of the VPC"
  value       = aws_vpc.main.ipv6_cidr_block
}

output "flow_log_id" {
  description = "The ID of the VPC Flow Log"
  value       = aws_flow_log.main.id
}
