terraform {
  required_version = ">= 1.3.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1" # Specify your desired AWS region
}

# Standard tags for resource identification and cost allocation
locals {
  standard_tags = {
    Terraform   = "true"
    Environment = "example"
  }
}

#
# KMS Key for encrypting logs
# -----------------------------------------------------------------------------
# A customer-managed KMS key provides centralized control over encryption keys.
# This key is used to encrypt CloudWatch logs for VPC Flow Logs.
resource "aws_kms_key" "log_encryption_key" {
  description             = "KMS key for encrypting CloudWatch log groups"
  deletion_window_in_days = 7 # Set a minimal but safe deletion window
  enable_key_rotation     = true

  tags = merge(
    local.standard_tags,
    {
      Name = "log-encryption-key"
    }
  )
}

#
# CloudWatch Log Group for VPC Flow Logs
# -----------------------------------------------------------------------------
# Centralized, encrypted logging is enabled for all VPC traffic.
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc/example-flow-logs"
  retention_in_days = 90 # Retain logs for a standard compliance period
  kms_key_id        = aws_kms_key.log_encryption_key.arn

  tags = merge(
    local.standard_tags,
    {
      Name = "vpc-flow-logs"
    }
  )
}

#
# IAM Role and Policy for VPC Flow Logs
# -----------------------------------------------------------------------------
# A dedicated IAM role with a least-privilege policy allows the VPC Flow Logs
# service to write logs to CloudWatch securely.
data "aws_iam_policy_document" "assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["vpc-flow-logs.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "vpc_flow_logs" {
  name               = "vpc-flow-logs-role"
  assume_role_policy = data.aws_iam_policy_document.assume_role.json
  tags               = local.standard_tags
}

data "aws_iam_policy_document" "vpc_flow_logs" {
  statement {
    effect = "Allow"
    actions = [
      "logs:CreateLogGroup",
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogGroups",
      "logs:DescribeLogStreams"
    ]
    # Restrict permissions to the specific log group
    resources = [aws_cloudwatch_log_group.vpc_flow_logs.arn]
  }
}

resource "aws_iam_policy" "vpc_flow_logs" {
  name   = "vpc-flow-logs-policy"
  policy = data.aws_iam_policy_document.vpc_flow_logs.json
}

resource "aws_iam_role_policy_attachment" "vpc_flow_logs" {
  role       = aws_iam_role.vpc_flow_logs.name
  policy_arn = aws_iam_policy.vpc_flow_logs.arn
}

#
# AWS Virtual Private Cloud (VPC)
# -----------------------------------------------------------------------------
# The VPC provides a logically isolated section of the AWS Cloud.
resource "aws_vpc" "main" {
  # Example CIDR block for the VPC. Use a range that suits your network plan.
  cidr_block = "10.0.0.0/16"

  # Enable DNS support and hostnames within the VPC.
  enable_dns_support   = true
  enable_dns_hostnames = true

  # Assign an AWS-managed IPv6 CIDR block to the VPC.
  assign_generated_ipv6_cidr_block = true

  tags = merge(
    local.standard_tags,
    {
      Name = "main-vpc"
    }
  )
}

#
# VPC Flow Log Configuration
# -----------------------------------------------------------------------------
# This resource captures IP traffic information for network interfaces in the VPC.
# Logs are delivered to the encrypted CloudWatch Log Group.
resource "aws_flow_log" "main" {
  # Ensure the IAM role is created before the flow log
  depends_on = [aws_iam_role_policy_attachment.vpc_flow_logs]

  log_destination      = aws_cloudwatch_log_group.vpc_flow_logs.arn
  log_destination_type = "cloud-watch-logs"
  iam_role_arn         = aws_iam_role.vpc_flow_logs.arn
  traffic_type         = "ALL" # Capture accepted and rejected traffic for complete visibility
  vpc_id               = aws_vpc.main.id

  tags = merge(
    local.standard_tags,
    {
      Name = "main-vpc-flow-log"
    }
  )
}
