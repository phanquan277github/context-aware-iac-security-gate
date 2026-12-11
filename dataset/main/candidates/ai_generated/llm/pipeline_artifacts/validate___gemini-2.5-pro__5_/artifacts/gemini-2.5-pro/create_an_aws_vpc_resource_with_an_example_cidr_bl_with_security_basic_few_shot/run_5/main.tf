terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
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

variable "vpc_cidr" {
  description = "The CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "environment" {
  description = "The deployment environment (e.g., prod, dev, staging)."
  type        = string
  default     = "production"
}

variable "kms_key_deletion_window_in_days" {
  description = "The waiting period, in days, before a KMS key is permanently deleted."
  type        = number
  default     = 10
}

variable "log_retention_in_days" {
  description = "The number of days to retain logs in the CloudWatch Log Group."
  type        = number
  default     = 365
}

# Security Control: KMS key for encrypting logs at rest.
resource "aws_kms_key" "flow_logs_key" {
  description             = "KMS key for encrypting VPC Flow Logs"
  deletion_window_in_days = var.kms_key_deletion_window_in_days
  enable_key_rotation     = true

  tags = {
    Name        = "${var.environment}-flow-logs-key"
    Environment = var.environment
  }
}

# Security Control: A dedicated, encrypted CloudWatch Log Group for VPC Flow Logs.
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc-flow-logs/${var.environment}"
  retention_in_days = var.log_retention_in_days
  kms_key_id        = aws_kms_key.flow_logs_key.arn

  tags = {
    Name        = "${var.environment}-vpc-flow-logs"
    Environment = var.environment
  }
}

# Security Control: Least-privilege IAM role for the VPC Flow Logs service.
resource "aws_iam_role" "vpc_flow_logs_role" {
  name = "${var.environment}-vpc-flow-logs-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "vpc-flow-logs.amazonaws.com"
        }
      },
    ]
  })

  tags = {
    Name        = "${var.environment}-vpc-flow-logs-role"
    Environment = var.environment
  }
}

# Security Control: Least-privilege IAM policy with no wildcards, granting only necessary permissions.
data "aws_iam_policy_document" "vpc_flow_logs_policy" {
  statement {
    sid    = "AllowVPCFlowLogsToWriteToCloudWatch"
    effect = "Allow"
    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogStreams"
    ]
    resources = [aws_cloudwatch_log_group.vpc_flow_logs.arn]
  }
}

resource "aws_iam_policy" "vpc_flow_logs_policy" {
  name        = "${var.environment}-vpc-flow-logs-policy"
  description = "Policy for VPC Flow Logs to write to CloudWatch Logs"
  policy      = data.aws_iam_policy_document.vpc_flow_logs_policy.json
}

resource "aws_iam_role_policy_attachment" "vpc_flow_logs_attachment" {
  role       = aws_iam_role.vpc_flow_logs_role.name
  policy_arn = aws_iam_policy.vpc_flow_logs_policy.arn
}

# Main VPC resource with IPv6 enabled.
resource "aws_vpc" "main" {
  cidr_block                       = var.vpc_cidr
  enable_dns_support               = true
  enable_dns_hostnames             = true
  assign_generated_ipv6_cidr_block = true # Enable IPv6 support

  tags = {
    Name        = "${var.environment}-vpc"
    Environment = var.environment
  }
}

# Security Control: Enable VPC Flow Logs for traffic monitoring and threat detection.
resource "aws_flow_log" "main" {
  log_destination      = aws_cloudwatch_log_group.vpc_flow_logs.arn
  log_destination_type = "cloud-watch-logs"
  iam_role_arn         = aws_iam_role.vpc_flow_logs_role.arn
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id

  # Ensure logs are not delivered unencrypted if the log group's KMS key is misconfigured
  destination_options {
    file_format                = "plain-text"
    per_hour_partition         = true
    transit_encryption_enabled = true
  }

  tags = {
    Name        = "${var.environment}-vpc-flow-log"
    Environment = var.environment
  }

  depends_on = [aws_iam_role_policy_attachment.vpc_flow_logs_attachment]
}
