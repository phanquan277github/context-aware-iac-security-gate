# Configure Terraform and AWS Provider
terraform {
  required_version = ">= 1.0.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"

  default_tags {
    tags = {
      Environment = "production"
      ManagedBy   = "terraform"
      Project     = "secure-vpc"
    }
  }
}

# VPC with IPv4 and IPv6 support
# Security: DNS hostnames enabled for private DNS resolution
# Security: DNS support enabled for VPC DNS resolution
resource "aws_vpc" "main" {
  cidr_block = "10.0.0.0/16"

  # Enable IPv6 with Amazon-provided CIDR block
  assign_generated_ipv6_cidr_block = true

  # Enable DNS support for private hosted zones and service endpoints
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name        = "secure-main-vpc"
    Description = "Secure VPC with IPv4 and IPv6 support"
  }
}

# VPC Flow Logs for network traffic monitoring and security analysis
# Security: Captures all traffic (ACCEPT and REJECT) for security auditing
resource "aws_flow_log" "main" {
  vpc_id                   = aws_vpc.main.id
  traffic_type             = "ALL"
  iam_role_arn             = aws_iam_role.flow_logs.arn
  log_destination_type     = "cloud-watch-logs"
  log_destination          = aws_cloudwatch_log_group.flow_logs.arn
  max_aggregation_interval = 60

  tags = {
    Name = "secure-main-vpc-flow-logs"
  }
}

# CloudWatch Log Group for VPC Flow Logs with encryption and retention
# Security: KMS encryption for log data at rest
# Security: Retention policy to manage log lifecycle
resource "aws_cloudwatch_log_group" "flow_logs" {
  name              = "/aws/vpc/flow-logs/secure-main-vpc"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.flow_logs.arn

  tags = {
    Name = "secure-main-vpc-flow-logs"
  }
}

# KMS Key for encrypting VPC Flow Logs
# Security: Customer-managed key for encryption at rest
# Security: Key rotation enabled for compliance
resource "aws_kms_key" "flow_logs" {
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
            "kms:EncryptionContext:aws:logs:arn" = "arn:aws:logs:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:log-group:/aws/vpc/flow-logs/*"
          }
        }
      }
    ]
  })

  tags = {
    Name = "secure-vpc-flow-logs-kms-key"
  }
}

resource "aws_kms_alias" "flow_logs" {
  name          = "alias/vpc-flow-logs-key"
  target_key_id = aws_kms_key.flow_logs.key_id
}

# IAM Role for VPC Flow Logs to write to CloudWatch
# Security: Least-privilege policy for flow logs only
resource "aws_iam_role" "flow_logs" {
  name = "vpc-flow-logs-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "vpc-flow-logs.amazonaws.com"
        }
        Action = "sts:AssumeRole"
        Condition = {
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
          ArnLike = {
            "aws:SourceArn" = "arn:aws:ec2:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:vpc-flow-log/*"
          }
        }
      }
    ]
  })

  tags = {
    Name = "vpc-flow-logs-role"
  }
}

resource "aws_iam_role_policy" "flow_logs" {
  name = "vpc-flow-logs-policy"
  role = aws_iam_role.flow_logs.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogGroups",
          "logs:DescribeLogStreams"
        ]
        Resource = "${aws_cloudwatch_log_group.flow_logs.arn}:*"
      }
    ]
  })
}

# Default Security Group - restrict all traffic by default
# Security: Deny all inbound and outbound traffic in default SG
resource "aws_default_security_group" "default" {
  vpc_id = aws_vpc.main.id

  # No ingress or egress rules - deny all traffic by default
  # Resources should use dedicated security groups with least-privilege rules

  tags = {
    Name        = "secure-main-vpc-default-sg"
    Description = "Default SG with all traffic denied - do not use"
  }
}

# Data sources for account and region information
data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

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

output "flow_log_group_arn" {
  description = "The ARN of the CloudWatch Log Group for Flow Logs"
  value       = aws_cloudwatch_log_group.flow_logs.arn
}
