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

variable "environment" {
  description = "The deployment environment (e.g., prod, dev, staging)."
  type        = string
  default     = "dev"
}

variable "vpc_cidr_block" {
  description = "The IPv4 CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "kms_key_deletion_window_in_days" {
  description = "The waiting period, in days, before a KMS key is permanently deleted."
  type        = number
  default     = 10
}

# Security Control: KMS key for encrypting VPC Flow Logs
resource "aws_kms_key" "flow_logs_key" {
  description             = "KMS key for encrypting VPC flow logs"
  enable_key_rotation     = true
  deletion_window_in_days = var.kms_key_deletion_window_in_days

  tags = {
    Name        = "${var.environment}-flow-logs-key"
    Environment = var.environment
  }
}

# Security Control: Encrypted CloudWatch Log Group for VPC Flow Logs
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc-flow-logs/${var.environment}"
  retention_in_days = 90 # Set a reasonable retention period for security analysis
  kms_key_id        = aws_kms_key.flow_logs_key.arn

  tags = {
    Name        = "${var.environment}-vpc-flow-logs"
    Environment = var.environment
  }
}

# Security Control: Least-privilege IAM role for the Flow Logs service
data "aws_iam_policy_document" "flow_logs_assume_role" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["vpc-flow-logs.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "flow_logs_role" {
  name               = "${var.environment}-flow-logs-role"
  assume_role_policy = data.aws_iam_policy_document.flow_logs_assume_role.json
}

# Security Control: Least-privilege IAM policy (no wildcards) for Flow Logs
data "aws_iam_policy_document" "flow_logs_policy" {
  statement {
    sid    = "AllowVPCFlowLogsToWriteToCloudWatch"
    effect = "Allow"
    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogGroups",
      "logs:DescribeLogStreams"
    ]
    # Restrict permissions to the specific log group
    resources = [aws_cloudwatch_log_group.vpc_flow_logs.arn]
  }
}

resource "aws_iam_role_policy" "flow_logs_policy" {
  name   = "${var.environment}-flow-logs-policy"
  role   = aws_iam_role.flow_logs_role.id
  policy = data.aws_iam_policy_document.flow_logs_policy.json
}

resource "aws_vpc" "secure_vpc" {
  cidr_block = var.vpc_cidr_block

  # Security Control: Enable IPv6 for modern networking standards
  assign_generated_ipv6_cidr_block = true

  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name        = "${var.environment}-vpc"
    Environment = var.environment
  }
}

# Security Control: Enable comprehensive VPC Flow Logs for traffic monitoring and threat detection
resource "aws_flow_log" "vpc_flow_log" {
  # Ensures that the IAM role is available before the flow log is created
  depends_on = [aws_iam_role_policy.flow_logs_policy]

  log_destination_type = "cloud-watch-logs"
  log_destination      = aws_cloudwatch_log_group.vpc_flow_logs.arn
  traffic_type         = "ALL" # Capture accepted, rejected, and no-data traffic
  vpc_id               = aws_vpc.secure_vpc.id
  iam_role_arn         = aws_iam_role.flow_logs_role.arn

  tags = {
    Name        = "${var.environment}-vpc-flow-log"
    Environment = var.environment
  }
}
