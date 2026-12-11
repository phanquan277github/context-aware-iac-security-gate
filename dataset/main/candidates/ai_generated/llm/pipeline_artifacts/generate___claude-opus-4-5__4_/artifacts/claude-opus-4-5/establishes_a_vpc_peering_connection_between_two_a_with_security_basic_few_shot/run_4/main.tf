terraform {
  required_version = ">= 1.0.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 4.0.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Environment name for tagging"
  type        = string
  default     = "production"
}

variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default = {
    ManagedBy = "terraform"
  }
}

# VPC "peer" with CIDR 10.0.0.0/24
resource "aws_vpc" "peer" {
  cidr_block           = "10.0.0.0/24"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(var.common_tags, {
    Name = "peer"
  })
}

# Enable VPC Flow Logs for peer VPC - security best practice for network monitoring
resource "aws_flow_log" "peer" {
  vpc_id               = aws_vpc.peer.id
  traffic_type         = "ALL"
  iam_role_arn         = aws_iam_role.flow_logs.arn
  log_destination_type = "cloud-watch-logs"
  log_destination      = aws_cloudwatch_log_group.flow_logs_peer.arn

  tags = merge(var.common_tags, {
    Name = "peer-vpc-flow-logs"
  })
}

resource "aws_cloudwatch_log_group" "flow_logs_peer" {
  name              = "/aws/vpc-flow-logs/peer"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.flow_logs.arn

  tags = var.common_tags
}

# VPC "base" with CIDR 10.1.0.0/24
resource "aws_vpc" "base" {
  cidr_block           = "10.1.0.0/24"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(var.common_tags, {
    Name = "base"
  })
}

# Enable VPC Flow Logs for base VPC - security best practice for network monitoring
resource "aws_flow_log" "base" {
  vpc_id               = aws_vpc.base.id
  traffic_type         = "ALL"
  iam_role_arn         = aws_iam_role.flow_logs.arn
  log_destination_type = "cloud-watch-logs"
  log_destination      = aws_cloudwatch_log_group.flow_logs_base.arn

  tags = merge(var.common_tags, {
    Name = "base-vpc-flow-logs"
  })
}

resource "aws_cloudwatch_log_group" "flow_logs_base" {
  name              = "/aws/vpc-flow-logs/base"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.flow_logs.arn

  tags = var.common_tags
}

# KMS key for encrypting flow logs - encryption at rest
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
          Service = "logs.${var.aws_region}.amazonaws.com"
        }
        Action = [
          "kms:Encrypt",
          "kms:Decrypt",
          "kms:ReEncrypt*",
          "kms:GenerateDataKey*",
          "kms:DescribeKey"
        ]
        Resource = "*"
        Condition = {
          ArnLike = {
            "kms:EncryptionContext:aws:logs:arn" = "arn:aws:logs:${var.aws_region}:${data.aws_caller_identity.current.account_id}:log-group:/aws/vpc-flow-logs/*"
          }
        }
      }
    ]
  })

  tags = var.common_tags
}

resource "aws_kms_alias" "flow_logs" {
  name          = "alias/vpc-flow-logs"
  target_key_id = aws_kms_key.flow_logs.key_id
}

# IAM role for VPC Flow Logs - least privilege principle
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
      }
    ]
  })

  tags = var.common_tags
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
        Resource = [
          aws_cloudwatch_log_group.flow_logs_peer.arn,
          "${aws_cloudwatch_log_group.flow_logs_peer.arn}:*",
          aws_cloudwatch_log_group.flow_logs_base.arn,
          "${aws_cloudwatch_log_group.flow_logs_base.arn}:*"
        ]
      }
    ]
  })
}

# VPC Peering Connection between peer and base VPCs
resource "aws_vpc_peering_connection" "pike" {
  vpc_id      = aws_vpc.peer.id
  peer_vpc_id = aws_vpc.base.id
  auto_accept = true

  # Enable DNS resolution for peered VPCs
  requester {
    allow_remote_vpc_dns_resolution = true
  }

  accepter {
    allow_remote_vpc_dns_resolution = true
  }

  tags = merge(var.common_tags, {
    Name = "pike"
    pike = "permissions"
  })
}

# Route table for peer VPC to route traffic to base VPC via peering
resource "aws_route_table" "peer" {
  vpc_id = aws_vpc.peer.id

  route {
    cidr_block                = aws_vpc.base.cidr_block
    vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
  }

  tags = merge(var.common_tags, {
    Name = "peer-rt"
  })
}

# Route table for base VPC to route traffic to peer VPC via peering
resource "aws_route_table" "base" {
  vpc_id = aws_vpc.base.id

  route {
    cidr_block                = aws_vpc.peer.cidr_block
    vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
  }

  tags = merge(var.common_tags, {
    Name = "base-rt"
  })
}

# Default security group for peer VPC - restrict all traffic by default
resource "aws_default_security_group" "peer" {
  vpc_id = aws_vpc.peer.id

  # No ingress or egress rules - blocks all traffic by default
  # Explicit security groups should be created for any required traffic

  tags = merge(var.common_tags, {
    Name = "peer-default-sg"
  })
}

# Default security group for base VPC - restrict all traffic by default
resource "aws_default_security_group" "base" {
  vpc_id = aws_vpc.base.id

  # No ingress or egress rules - blocks all traffic by default
  # Explicit security groups should be created for any required traffic

  tags = merge(var.common_tags, {
    Name = "base-default-sg"
  })
}

data "aws_caller_identity" "current" {}

output "peer_vpc_id" {
  description = "ID of the peer VPC"
  value       = aws_vpc.peer.id
}

output "base_vpc_id" {
  description = "ID of the base VPC"
  value       = aws_vpc.base.id
}

output "peering_connection_id" {
  description = "ID of the VPC peering connection"
  value       = aws_vpc_peering_connection.pike.id
}
