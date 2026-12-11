terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

locals {
  tags = {
    Terraform   = "true"
    Environment = "security-hardened"
  }
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}
data "aws_partition" "current" {}

resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(local.tags, {
    Name = "main-vpc"
  })
}

# KMS Key for encrypting CloudWatch Logs for VPC Flow Logs
# CKV_AWS_7, CKV_AWS_33, AVD-AWS-0039, AVD-AWS-0065
resource "aws_kms_key" "flow_logs" {
  description             = "KMS key for VPC Flow Log encryption"
  deletion_window_in_days = 10
  enable_key_rotation     = true
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Sid    = "EnableIAMUserPermissions",
        Effect = "Allow",
        Principal = {
          AWS = "arn:${data.aws_partition.current.partition}:iam::${data.aws_caller_identity.current.account_id}:root"
        },
        Action   = "kms:*",
        Resource = "*"
      },
      {
        Sid    = "AllowVPCFlowLogsService",
        Effect = "Allow",
        Principal = {
          Service = "logs.${data.aws_region.current.name}.amazonaws.com"
        },
        Action = [
          "kms:Encrypt*",
          "kms:Decrypt*",
          "kms:ReEncrypt*",
          "kms:GenerateDataKey*",
          "kms:Describe*"
        ],
        Resource = "*",
        Condition = {
          ArnLike = {
            "kms:EncryptionContext:aws:logs:log-group-arn" = "arn:${data.aws_partition.current.partition}:logs:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:log-group:/aws/vpc/flow-logs/*"
          }
        }
      }
    ]
  })

  tags = merge(local.tags, {
    Name = "vpc-flow-logs-key"
  })
}

# CloudWatch Log Group for VPC Flow Logs
# CKV_AWS_84, CKV_AWS_158, AVD-AWS-0017
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc/flow-logs/${aws_vpc.main.id}"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.flow_logs.arn

  tags = merge(local.tags, {
    Name = "vpc-flow-logs-lg"
  })
}

# IAM Role for VPC Flow Logs
resource "aws_iam_role" "flow_logs_role" {
  name = "vpc-flow-logs-role-${aws_vpc.main.id}"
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

  tags = merge(local.tags, {
    Name = "vpc-flow-logs-role"
  })
}

# Least-privilege IAM Policy for VPC Flow Logs Role
# CKV_AWS_290, CKV_AWS_355, CKV_AWS_111
resource "aws_iam_role_policy" "flow_logs_policy" {
  name = "vpc-flow-logs-policy"
  role = aws_iam_role.flow_logs_role.id
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogStreams",
          "logs:CreateLogGroup"
        ],
        Effect   = "Allow",
        Resource = "${aws_cloudwatch_log_group.vpc_flow_logs.arn}:*"
      }
    ]
  })
}

# VPC Flow Log Configuration
# CKV_AWS_126, AVD-AWS-0109
resource "aws_flow_log" "main" {
  iam_role_arn         = aws_iam_role.flow_logs_role.arn
  log_destination_type = "cloud-watch-logs"
  log_group_name       = aws_cloudwatch_log_group.vpc_flow_logs.name
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id
  log_format           = "$${version} $${account-id} $${interface-id} $${srcaddr} $${dstaddr} $${srcport} $${dstport} $${protocol} $${packets} $${bytes} $${start} $${end} $${action} $${log-status}"

  tags = merge(local.tags, {
    Name = "main-vpc-flow-log"
  })
}

# Secure default security group by removing all rules
# CKV2_AWS_12, AVD-AWS-0178
resource "aws_default_security_group" "default" {
  vpc_id = aws_vpc.main.id

  # No ingress rules
  ingress = []

  # No egress rules
  egress = []

  tags = merge(local.tags, {
    Name = "default-sg-lockdown"
  })
}

# Network ACL for the VPC with specified rules
# CKV2_AWS_1
resource "aws_network_acl" "main" {
  vpc_id = aws_vpc.main.id

  # Ingress rule to allow TCP traffic from 10.3.0.0/18 on port 80
  ingress {
    protocol   = "tcp"
    rule_no    = 100
    action     = "allow"
    cidr_block = "10.3.0.0/18"
    from_port  = 80
    to_port    = 80
  }

  # Ingress rule for return traffic from allowed egress on port 443
  ingress {
    protocol   = "tcp"
    rule_no    = 101
    action     = "allow"
    cidr_block = "10.3.0.0/18"
    from_port  = 1024
    to_port    = 65535
  }

  # Egress rule to allow TCP traffic to 10.3.0.0/18 on port 443
  egress {
    protocol   = "tcp"
    rule_no    = 100
    action     = "allow"
    cidr_block = "10.3.0.0/18"
    from_port  = 443
    to_port    = 443
  }

  # Egress rule for return traffic from allowed ingress on port 80
  egress {
    protocol   = "tcp"
    rule_no    = 101
    action     = "allow"
    cidr_block = "10.3.0.0/18"
    from_port  = 1024
    to_port    = 65535
  }

  tags = merge(local.tags, {
    Name = "main-nacl"
  })
}
