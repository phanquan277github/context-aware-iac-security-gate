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

variable "aws_region" {
  description = "The AWS region to deploy resources in."
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "The deployment environment name (e.g., prod, dev)."
  type        = string
  default     = "security-demo"
}

variable "vpc_cidr" {
  description = "The CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "log_retention_days" {
  description = "Number of days to retain CloudWatch logs."
  type        = number
  default     = 365
}

variable "common_tags" {
  description = "Common tags to apply to all resources."
  type        = map(string)
  default = {
    ManagedBy   = "Terraform"
    Environment = "security-demo"
  }
}

# KMS Key for encrypting logs at rest
resource "aws_kms_key" "logs_key" {
  description             = "KMS key for encrypting CloudWatch logs"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  policy = jsonencode({
    Version = "2012-10-17",
    Id      = "kms-log-encryption-policy",
    Statement = [
      {
        Sid    = "Enable IAM User Permissions",
        Effect = "Allow",
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        },
        Action   = "kms:*",
        Resource = "*"
      },
      {
        # Security Control: Allow VPC Flow Logs service to use the key for encryption
        Sid    = "AllowVPCFlowLogsEncryption",
        Effect = "Allow",
        Principal = {
          Service = "logs.${var.aws_region}.amazonaws.com"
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
          ArnEquals = {
            "kms:EncryptionContext:aws:logs:arn" = "arn:aws:logs:${var.aws_region}:${data.aws_caller_identity.current.account_id}:log-group:${aws_cloudwatch_log_group.vpc_flow_logs.name}"
          }
        }
      }
    ]
  })
  tags = var.common_tags
}

resource "aws_kms_alias" "logs_key" {
  name          = "alias/${var.environment}-logs-key"
  target_key_id = aws_kms_key.logs_key.id
}

data "aws_caller_identity" "current" {}

# Main VPC configuration
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(var.common_tags, {
    Name = "${var.environment}-main-vpc"
  })
}

# Logging Control: CloudWatch Log Group for VPC Flow Logs
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc/${var.environment}-flow-logs"
  retention_in_days = var.log_retention_days
  # Encryption Control: Encrypt logs at rest using a customer-managed KMS key
  kms_key_id = aws_kms_key.logs_key.arn

  tags = merge(var.common_tags, {
    Name = "${var.environment}-vpc-flow-logs"
  })
}

# Access Control: IAM Role for VPC Flow Logs to publish to CloudWatch
resource "aws_iam_role" "vpc_flow_logs_role" {
  name               = "${var.environment}-vpc-flow-logs-role"
  assume_role_policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [
      {
        Action    = "sts:AssumeRole"
        Effect    = "Allow"
        Principal = {
          Service = "vpc-flow-logs.amazonaws.com"
        }
      }
    ]
  })
  tags = var.common_tags
}

# Access Control: Least-privilege IAM policy for VPC Flow Logs
resource "aws_iam_policy" "vpc_flow_logs_policy" {
  name        = "${var.environment}-vpc-flow-logs-policy"
  description = "Allows VPC Flow Logs to publish to CloudWatch Logs"
  policy = jsonencode({
    Version   = "2012-10-17"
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
        Resource = "${aws_cloudwatch_log_group.vpc_flow_logs.arn}:*"
      }
    ]
  })
  tags = var.common_tags
}

resource "aws_iam_role_policy_attachment" "vpc_flow_logs_attach" {
  role       = aws_iam_role.vpc_flow_logs_role.name
  policy_arn = aws_iam_policy.vpc_flow_logs_policy.arn
}

# Logging Control: Enable VPC Flow Logs for all traffic
resource "aws_flow_log" "main_vpc" {
  iam_role_arn    = aws_iam_role.vpc_flow_logs_role.arn
  log_destination = aws_cloudwatch_log_group.vpc_flow_logs.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.main.id

  tags = merge(var.common_tags, {
    Name = "${var.environment}-vpc-flow-log"
  })
}

# Network ACL linked to the VPC for network traffic control
resource "aws_network_acl" "main" {
  vpc_id = aws_vpc.main.id

  tags = merge(var.common_tags, {
    Name = "${var.environment}-main-nacl"
  })
}

# Access Control: Allow specific ingress traffic based on least privilege
resource "aws_network_acl_rule" "allow_ingress_http" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  egress         = false
  protocol       = "tcp" # TCP protocol
  rule_action    = "allow"
  # No Public Exposure: CIDR is a private range, not 0.0.0.0/0
  cidr_block     = "10.3.0.0/18"
  from_port      = 80
  to_port        = 80
}

# Access Control: Allow specific egress traffic based on least privilege
resource "aws_network_acl_rule" "allow_egress_https" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  egress         = true
  protocol       = "tcp" # TCP protocol
  rule_action    = "allow"
  # No Public Exposure: CIDR is a private range, not 0.0.0.0/0
  cidr_block     = "10.3.0.0/18"
  from_port      = 443
  to_port        = 443
}
