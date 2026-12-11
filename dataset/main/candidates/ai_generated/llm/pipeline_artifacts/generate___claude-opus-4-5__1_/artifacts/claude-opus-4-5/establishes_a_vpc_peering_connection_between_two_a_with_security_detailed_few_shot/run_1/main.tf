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

# Peer VPC
resource "aws_vpc" "peer" {
  cidr_block           = "10.0.0.0/24"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "peer"
  }
}

# Base VPC
resource "aws_vpc" "base" {
  cidr_block           = "10.1.0.0/24"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "base"
  }
}

# VPC Flow Logs for Peer VPC
resource "aws_flow_log" "peer" {
  iam_role_arn    = aws_iam_role.flow_log_role.arn
  log_destination = aws_cloudwatch_log_group.peer_flow_log.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.peer.id

  tags = {
    Name = "peer-flow-log"
  }
}

# VPC Flow Logs for Base VPC
resource "aws_flow_log" "base" {
  iam_role_arn    = aws_iam_role.flow_log_role.arn
  log_destination = aws_cloudwatch_log_group.base_flow_log.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.base.id

  tags = {
    Name = "base-flow-log"
  }
}

# KMS Key for CloudWatch Log Group encryption
resource "aws_kms_key" "flow_log" {
  description             = "KMS key for VPC Flow Log encryption"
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
            "kms:EncryptionContext:aws:logs:arn" = "arn:aws:logs:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:log-group:*"
          }
        }
      }
    ]
  })

  tags = {
    Name = "flow-log-kms-key"
  }
}

resource "aws_kms_alias" "flow_log" {
  name          = "alias/flow-log-key"
  target_key_id = aws_kms_key.flow_log.key_id
}

# CloudWatch Log Group for Peer VPC Flow Logs
resource "aws_cloudwatch_log_group" "peer_flow_log" {
  name              = "/aws/vpc/peer-flow-log"
  retention_in_days = 365
  kms_key_id        = aws_kms_key.flow_log.arn

  tags = {
    Name = "peer-flow-log"
  }
}

# CloudWatch Log Group for Base VPC Flow Logs
resource "aws_cloudwatch_log_group" "base_flow_log" {
  name              = "/aws/vpc/base-flow-log"
  retention_in_days = 365
  kms_key_id        = aws_kms_key.flow_log.arn

  tags = {
    Name = "base-flow-log"
  }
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
    Name = "vpc-flow-log-role"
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
        Effect = "Allow"
        Resource = [
          aws_cloudwatch_log_group.peer_flow_log.arn,
          "${aws_cloudwatch_log_group.peer_flow_log.arn}:*",
          aws_cloudwatch_log_group.base_flow_log.arn,
          "${aws_cloudwatch_log_group.base_flow_log.arn}:*"
        ]
      }
    ]
  })
}

# VPC Peering Connection
resource "aws_vpc_peering_connection" "pike" {
  peer_vpc_id = aws_vpc.peer.id
  vpc_id      = aws_vpc.base.id
  auto_accept = true

  accepter {
    allow_remote_vpc_dns_resolution = true
  }

  requester {
    allow_remote_vpc_dns_resolution = true
  }

  tags = {
    Name = "pike"
    pike = "permissions"
  }
}

# Default security group for Peer VPC - remove all rules
resource "aws_default_security_group" "peer" {
  vpc_id = aws_vpc.peer.id

  tags = {
    Name = "peer-default-sg"
  }
}

# Default security group for Base VPC - remove all rules
resource "aws_default_security_group" "base" {
  vpc_id = aws_vpc.base.id

  tags = {
    Name = "base-default-sg"
  }
}

# Data sources
data "aws_caller_identity" "current" {}
data "aws_region" "current" {}
