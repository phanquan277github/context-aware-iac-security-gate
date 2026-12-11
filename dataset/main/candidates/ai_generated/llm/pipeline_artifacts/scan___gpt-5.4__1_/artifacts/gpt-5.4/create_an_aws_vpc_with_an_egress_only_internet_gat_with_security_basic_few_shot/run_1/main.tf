terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = var.common_tags
  }
}

data "aws_region" "current" {}

data "aws_caller_identity" "current" {}

# KMS key for VPC Flow Logs encryption
resource "aws_kms_key" "vpc_flow_logs" {
  description             = "KMS key for VPC Flow Logs encryption"
  enable_key_rotation     = true
  deletion_window_in_days = 30

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowRootAccountAdmin"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action = [
          "kms:CreateAlias",
          "kms:CreateGrant",
          "kms:DescribeKey",
          "kms:EnableKey",
          "kms:GetKeyPolicy",
          "kms:GetKeyRotationStatus",
          "kms:ListAliases",
          "kms:ListGrants",
          "kms:ListKeyPolicies",
          "kms:ListResourceTags",
          "kms:PutKeyPolicy",
          "kms:ScheduleKeyDeletion",
          "kms:TagResource",
          "kms:UntagResource",
          "kms:UpdateAlias",
          "kms:UpdateKeyDescription"
        ]
        Resource = aws_kms_key.vpc_flow_logs.arn
      },
      {
        Sid    = "AllowCloudWatchLogsUseOfKey"
        Effect = "Allow"
        Principal = {
          Service = "logs.${data.aws_region.current.name}.amazonaws.com"
        }
        Action = [
          "kms:Decrypt",
          "kms:Encrypt",
          "kms:GenerateDataKey",
          "kms:ReEncryptFrom",
          "kms:ReEncryptTo",
          "kms:DescribeKey"
        ]
        Resource = aws_kms_key.vpc_flow_logs.arn
      }
    ]
  })

  tags = merge(var.common_tags, {
    Name = "${var.environment}-vpc-flow-logs-kms"
  })
}

resource "aws_kms_alias" "vpc_flow_logs" {
  name          = "alias/${var.environment}-vpc-flow-logs"
  target_key_id = aws_kms_key.vpc_flow_logs.key_id
}

# CloudWatch Log Group for VPC Flow Logs
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc/${var.environment}/flow-logs"
  retention_in_days = var.flow_logs_retention_in_days
  kms_key_id        = aws_kms_key.vpc_flow_logs.arn

  tags = merge(var.common_tags, {
    Name = "${var.environment}-vpc-flow-logs"
  })
}

# IAM trust policy for VPC Flow Logs delivery
data "aws_iam_policy_document" "vpc_flow_logs_assume_role" {
  statement {
    sid     = "AllowVPCAssumeRole"
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["vpc-flow-logs.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "vpc_flow_logs" {
  name               = "${var.environment}-vpc-flow-logs-role"
  assume_role_policy = data.aws_iam_policy_document.vpc_flow_logs_assume_role.json

  tags = merge(var.common_tags, {
    Name = "${var.environment}-vpc-flow-logs-role"
  })
}

# Least-privilege IAM policy for publishing VPC Flow Logs to CloudWatch
data "aws_iam_policy_document" "vpc_flow_logs_to_cw" {
  statement {
    sid    = "AllowCreateLogDelivery"
    effect = "Allow"
    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogGroups",
      "logs:DescribeLogStreams"
    ]
    resources = [
      aws_cloudwatch_log_group.vpc_flow_logs.arn,
      "${aws_cloudwatch_log_group.vpc_flow_logs.arn}:log-stream:*"
    ]
  }
}

resource "aws_iam_policy" "vpc_flow_logs_to_cw" {
  name        = "${var.environment}-vpc-flow-logs-to-cw"
  description = "Least-privilege policy for VPC Flow Logs delivery to CloudWatch"
  policy      = data.aws_iam_policy_document.vpc_flow_logs_to_cw.json

  tags = merge(var.common_tags, {
    Name = "${var.environment}-vpc-flow-logs-to-cw"
  })
}

resource "aws_iam_role_policy_attachment" "vpc_flow_logs_to_cw" {
  role       = aws_iam_role.vpc_flow_logs.name
  policy_arn = aws_iam_policy.vpc_flow_logs_to_cw.arn
}

# Secure VPC with DNS support enabled
resource "aws_vpc" "this" {
  cidr_block                       = var.vpc_cidr
  assign_generated_ipv6_cidr_block = true
  enable_dns_support              = true
  enable_dns_hostnames            = true

  tags = merge(var.common_tags, {
    Name = "${var.environment}-vpc"
  })
}

# Egress-only Internet Gateway for IPv6 outbound-only traffic
resource "aws_egress_only_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id

  tags = merge(var.common_tags, {
    Name = "${var.environment}-eigw"
  })
}

# VPC Flow Logs enabled for audit visibility
resource "aws_flow_log" "vpc" {
  iam_role_arn             = aws_iam_role.vpc_flow_logs.arn
  log_destination          = aws_cloudwatch_log_group.vpc_flow_logs.arn
  log_destination_type     = "cloud-watch-logs"
  traffic_type             = "ALL"
  vpc_id                   = aws_vpc.this.id
  max_aggregation_interval = 600

  tags = merge(var.common_tags, {
    Name = "${var.environment}-vpc-flow-log"
  })
}

variable "aws_region" {
  description = "AWS region for resources"
  type        = string
}

variable "environment" {
  description = "Environment name used for resource naming"
  type        = string
}

variable "vpc_cidr" {
  description = "IPv4 CIDR block for the VPC"
  type        = string
}

variable "flow_logs_retention_in_days" {
  description = "Retention period for VPC Flow Logs in CloudWatch"
  type        = number
  default     = 90
}

variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default     = {}
}
