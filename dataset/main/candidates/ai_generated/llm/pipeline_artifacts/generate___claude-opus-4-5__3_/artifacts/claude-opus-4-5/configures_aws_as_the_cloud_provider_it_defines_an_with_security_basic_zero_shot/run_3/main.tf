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

# VPC Flow Logs for network monitoring and security analysis
resource "aws_flow_log" "vpc_flow_log" {
  vpc_id                   = aws_vpc.main.id
  traffic_type             = "ALL"
  iam_role_arn             = aws_iam_role.flow_log_role.arn
  log_destination_type     = "cloud-watch-logs"
  log_destination          = aws_cloudwatch_log_group.flow_log_group.arn
  max_aggregation_interval = 60

  tags = {
    Name        = "main-vpc-flow-logs"
    Environment = "production"
    ManagedBy   = "terraform"
  }
}

# CloudWatch Log Group for VPC Flow Logs with encryption and retention
resource "aws_cloudwatch_log_group" "flow_log_group" {
  name              = "/aws/vpc/main-vpc-flow-logs"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.flow_logs_key.arn

  tags = {
    Name        = "vpc-flow-logs"
    Environment = "production"
    ManagedBy   = "terraform"
  }
}

# KMS key for encrypting flow logs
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
  name          = "alias/vpc-flow-logs-key"
  target_key_id = aws_kms_key.flow_logs_key.key_id
}

# IAM role for VPC Flow Logs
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

# Network ACL with explicit deny-all default and specific allow rules
resource "aws_network_acl" "main" {
  vpc_id = aws_vpc.main.id

  # Ingress rule: Allow TCP traffic from 10.3.0.0/18 on port 80
  ingress {
    protocol   = "tcp"
    rule_no    = 100
    action     = "allow"
    cidr_block = "10.3.0.0/18"
    from_port  = 80
    to_port    = 80
  }

  # Ingress rule: Allow ephemeral ports for return traffic from HTTPS connections
  # Required for the response to egress HTTPS traffic
  ingress {
    protocol   = "tcp"
    rule_no    = 110
    action     = "allow"
    cidr_block = "10.3.0.0/18"
    from_port  = 1024
    to_port    = 65535
  }

  # Explicit deny for all other ingress traffic (security best practice)
  ingress {
    protocol   = "all"
    rule_no    = 32766
    action     = "deny"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  # Egress rule: Allow TCP traffic to 10.3.0.0/18 on port 443 (HTTPS)
  egress {
    protocol   = "tcp"
    rule_no    = 100
    action     = "allow"
    cidr_block = "10.3.0.0/18"
    from_port  = 443
    to_port    = 443
  }

  # Egress rule: Allow ephemeral ports for return traffic from HTTP connections
  # Required for the response to ingress HTTP traffic
  egress {
    protocol   = "tcp"
    rule_no    = 110
    action     = "allow"
    cidr_block = "10.3.0.0/18"
    from_port  = 1024
    to_port    = 65535
  }

  # Explicit deny for all other egress traffic (security best practice)
  egress {
    protocol   = "all"
    rule_no    = 32766
    action     = "deny"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  tags = {
    Name        = "main-nacl"
    Environment = "production"
    ManagedBy   = "terraform"
  }
}

# Data sources for dynamic account and region references
data "aws_caller_identity" "current" {}
data "aws_region" "current" {}
