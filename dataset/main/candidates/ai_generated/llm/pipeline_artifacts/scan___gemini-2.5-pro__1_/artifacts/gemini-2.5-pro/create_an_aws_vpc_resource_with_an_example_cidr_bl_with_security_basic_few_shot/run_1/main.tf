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
  description = "AWS region for the infrastructure."
  type        = string
  default     = "us-east-1"
}

variable "vpc_cidr" {
  description = "The CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "environment" {
  description = "The deployment environment name (e.g., prod, dev)."
  type        = string
  default     = "dev"
}

variable "common_tags" {
  description = "A map of common tags to apply to all resources."
  type        = map(string)
  default     = {}
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

resource "aws_vpc" "main" {
  # Example CIDR block for the VPC
  cidr_block = var.vpc_cidr

  # Security Control: Enable IPv6 support for modern networking
  assign_generated_ipv6_cidr_block = true

  # Enable DNS support for private DNS resolution, a common requirement
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-main-vpc"
    }
  )
}

# --- VPC Flow Logging Resources (Security Best Practice) ---

# KMS key for encrypting CloudWatch logs
resource "aws_kms_key" "flow_logs_key" {
  description             = "KMS key for encrypting VPC Flow Logs"
  deletion_window_in_days = 10

  # Security Control: Enable automatic key rotation for the CMK
  enable_key_rotation = true

  # Security Control: IAM policy to control access to the KMS key
  policy = data.aws_iam_policy_document.flow_logs_key_policy.json

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-flow-logs-key"
    }
  )
}

# Security Control: Least-privilege IAM policy for the KMS key
data "aws_iam_policy_document" "flow_logs_key_policy" {
  statement {
    sid    = "Enable IAM User Permissions"
    effect = "Allow"
    actions = [
      "kms:*",
    ]
    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"]
    }
    resources = ["*"]
  }

  statement {
    sid    = "Allow CloudWatch Logs service to use the key"
    effect = "Allow"
    actions = [
      "kms:Encrypt*",
      "kms:Decrypt*",
      "kms:ReEncrypt*",
      "kms:GenerateDataKey*",
      "kms:Describe*",
    ]
    principals {
      type        = "Service"
      identifiers = ["logs.${data.aws_region.current.name}.amazonaws.com"]
    }
    # Per AWS documentation, this must be "*" for the CloudWatch Logs service principal.
    # The security is enforced by restricting the principal to the AWS service in the specific region.
    resources = ["*"]
  }
}

# CloudWatch Log Group to store VPC Flow Logs
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name = "/aws/vpc-flow-logs/${var.environment}"

  # Security Control: Encrypt log data at rest using the dedicated KMS key
  kms_key_id = aws_kms_key.flow_logs_key.arn

  # Set a retention period for logs to manage costs and comply with data policies
  retention_in_days = 90

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-vpc-flow-logs"
    }
  )
}

# Security Control: IAM Role for VPC Flow Logs with a least-privilege trust policy
resource "aws_iam_role" "flow_logs_role" {
  name = "${var.environment}-vpc-flow-logs-role"
  assume_role_policy = jsonencode({
    Version   = "2012-10-17",
    Statement = [
      {
        Action    = "sts:AssumeRole",
        Effect    = "Allow",
        Principal = {
          Service = "vpc-flow-logs.amazonaws.com"
        }
      }
    ]
  })

  tags = var.common_tags
}

# Security Control: IAM Policy defining the least-privilege permissions for the Flow Logs role
resource "aws_iam_policy" "flow_logs_policy" {
  name        = "${var.environment}-vpc-flow-logs-policy"
  description = "Allows VPC Flow Logs to publish to a specific CloudWatch Log Group"
  policy = jsonencode({
    Version   = "2012-10-17",
    Statement = [
      {
        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogStreams"
        ],
        Effect   = "Allow",
        # Resource is scoped to the specific log group ARN, avoiding wildcards
        Resource = aws_cloudwatch_log_group.vpc_flow_logs.arn
      }
    ]
  })
}

# Attach the least-privilege policy to the role
resource "aws_iam_role_policy_attachment" "flow_logs_attachment" {
  role       = aws_iam_role.flow_logs_role.name
  policy_arn = aws_iam_policy.flow_logs_policy.arn
}

# Security Control: VPC Flow Log to capture all IP traffic for monitoring and analysis
resource "aws_flow_log" "main" {
  # Deliver logs to the encrypted CloudWatch Log Group via the IAM role
  log_destination_type = "cloud-watch-logs"
  log_group_name       = aws_cloudwatch_log_group.vpc_flow_logs.name
  iam_role_arn         = aws_iam_role.flow_logs_role.arn

  # Log all traffic (accepted and rejected) for comprehensive security monitoring
  traffic_type = "ALL"

  # Associate the flow log with the created VPC
  vpc_id = aws_vpc.main.id

  # Use a detailed log format for richer data analysis and threat hunting
  log_format = "$${version} $${account-id} $${interface-id} $${srcaddr} $${dstaddr} $${srcport} $${dstport} $${protocol} $${packets} $${bytes} $${start} $${end} $${action} $${log-status} $${vpc-id} $${subnet-id} $${instance-id} $${tcp-flags} $${type} $${pkt-srcaddr} $${pkt-dstaddr} $${region} $${az-id} $${sublocation-type} $${sublocation-id} $${pkt-src-aws-service} $${pkt-dst-aws-service} $${flow-direction} $${traffic-path}"

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-main-vpc-flow-log"
    }
  )

  depends_on = [aws_iam_role_policy_attachment.flow_logs_attachment]
}
