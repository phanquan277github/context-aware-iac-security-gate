# Provider configuration with required version constraints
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
}

# VPC with IPv4 and IPv6 support
# Security: DNS hostnames and support enabled for proper AWS service integration
# Security: IPv6 uses AWS-assigned CIDR (Amazon pool) for global uniqueness
resource "aws_vpc" "main" {
  cidr_block                       = "10.0.0.0/16"
  assign_generated_ipv6_cidr_block = true

  # Enable DNS support for VPC endpoints and service discovery
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name        = "secure-vpc"
    Environment = "production"
    ManagedBy   = "terraform"
    Security    = "compliant"
  }
}

# VPC Flow Logs for network traffic monitoring and security analysis
# Security: Captures all traffic (ACCEPT and REJECT) for comprehensive visibility
resource "aws_flow_log" "main" {
  vpc_id                   = aws_vpc.main.id
  traffic_type             = "ALL"
  log_destination_type     = "cloud-watch-logs"
  log_destination          = aws_cloudwatch_log_group.vpc_flow_logs.arn
  iam_role_arn             = aws_iam_role.vpc_flow_logs.arn
  max_aggregation_interval = 60

  tags = {
    Name        = "secure-vpc-flow-logs"
    Environment = "production"
    ManagedBy   = "terraform"
  }
}

# CloudWatch Log Group for VPC Flow Logs with encryption and retention
# Security: KMS encryption for logs at rest, 90-day retention for compliance
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc/secure-vpc-flow-logs"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.vpc_logs.arn

  tags = {
    Name        = "secure-vpc-flow-logs"
    Environment = "production"
    ManagedBy   = "terraform"
  }
}

# KMS Key for encrypting VPC Flow Logs
# Security: Customer-managed key with automatic rotation enabled
resource "aws_kms_key" "vpc_logs" {
  description             = "KMS key for VPC Flow Logs encryption"
  deletion_window_in_days = 30
  enable_key_rotation     = true

  # Security: Least-privilege key policy
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "EnableRootAccountPermissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      },
      {
        Sid    = "AllowCloudWatchLogs"
        Effect = "Allow"
        Principal = {
          Service = "logs.${data.aws_region.current.name}.amazonaws.com"
        }
        Action = [
          "kms:Encrypt",
          "kms:Decrypt",
          "kms:GenerateDataKey*",
          "kms:DescribeKey"
        ]
        Resource = "*"
        Condition = {
          ArnLike = {
            "kms:EncryptionContext:aws:logs:arn" = "arn:aws:logs:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:log-group:/aws/vpc/secure-vpc-flow-logs"
          }
        }
      }
    ]
  })

  tags = {
    Name        = "secure-vpc-logs-kms-key"
    Environment = "production"
    ManagedBy   = "terraform"
  }
}

resource "aws_kms_alias" "vpc_logs" {
  name          = "alias/secure-vpc-logs-key"
  target_key_id = aws_kms_key.vpc_logs.key_id
}

# IAM Role for VPC Flow Logs
# Security: Least-privilege permissions for publishing logs only
resource "aws_iam_role" "vpc_flow_logs" {
  name = "secure-vpc-flow-logs-role"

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
    Name        = "secure-vpc-flow-logs-role"
    Environment = "production"
    ManagedBy   = "terraform"
  }
}

# Security: Minimal permissions required for flow log publishing
resource "aws_iam_role_policy" "vpc_flow_logs" {
  name = "secure-vpc-flow-logs-policy"
  role = aws_iam_role.vpc_flow_logs.id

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
        Resource = "${aws_cloudwatch_log_group.vpc_flow_logs.arn}:*"
      }
    ]
  })
}

# Default Security Group - restrictive by default
# Security: Removes all default rules to enforce explicit security group creation
resource "aws_default_security_group" "default" {
  vpc_id = aws_vpc.main.id

  # No ingress or egress rules - all traffic blocked by default
  # This forces explicit security group creation for resources

  tags = {
    Name        = "secure-vpc-default-sg-restricted"
    Environment = "production"
    ManagedBy   = "terraform"
    Note        = "Intentionally restrictive - create explicit security groups for resources"
  }
}

# Data sources for account and region information
data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# Outputs for reference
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
