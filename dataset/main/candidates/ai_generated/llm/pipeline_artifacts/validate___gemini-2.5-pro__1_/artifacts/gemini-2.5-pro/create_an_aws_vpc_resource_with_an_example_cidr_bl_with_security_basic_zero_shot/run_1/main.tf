terraform {
  required_version = ">= 1.0"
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

# KMS Key for encrypting logs and other resources
resource "aws_kms_key" "main" {
  description             = "KMS key for encrypting VPC-related logs"
  deletion_window_in_days = 7
  enable_key_rotation     = true

  tags = {
    Name = "main-kms-key"
  }
}

# CloudWatch Log Group for VPC Flow Logs
# Security: Captures all IP traffic for monitoring and anomaly detection. Encrypted with a customer-managed KMS key.
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc-flow-logs/main"
  retention_in_days = 90 # Security: Retain logs for a defined period for auditing
  kms_key_id        = aws_kms_key.main.arn

  tags = {
    Name = "main-vpc-flow-logs-group"
  }
}

# IAM Role for VPC Flow Logs to publish to CloudWatch
# Security: Least-privilege role allowing only the flow logs service to write to CloudWatch.
resource "aws_iam_role" "vpc_flow_logs" {
  name = "vpc-flow-logs-role"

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
    Name = "vpc-flow-logs-role"
  }
}

# IAM Policy for the Flow Logs role
# Security: Grants minimal permissions needed to create log streams and put log events into the specific CloudWatch Log Group.
resource "aws_iam_policy" "vpc_flow_logs" {
  name        = "vpc-flow-logs-policy"
  description = "Allows VPC Flow Logs to publish to CloudWatch Logs"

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
        Resource = "${aws_cloudwatch_log_group.vpc_flow_logs.arn}:*"
      }
    ]
  })
}

# Attach the policy to the role
resource "aws_iam_role_policy_attachment" "vpc_flow_logs" {
  role       = aws_iam_role.vpc_flow_logs.name
  policy_arn = aws_iam_policy.vpc_flow_logs.arn
}

# AWS VPC Resource
resource "aws_vpc" "main" {
  # Security: Using a private CIDR block for the internal network.
  cidr_block = "10.0.0.0/16"

  # Security: Enabling IPv6 provides a larger address space and avoids NAT complexities.
  assign_generated_ipv6_cidr_block = true

  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "main-vpc"
  }
}

# VPC Flow Log Resource
# Security: Enables detailed logging of all network traffic within the VPC for security analysis and troubleshooting.
resource "aws_flow_log" "main" {
  iam_role_arn         = aws_iam_role.vpc_flow_logs.arn
  log_destination_type = "cloud-watch-logs"
  log_destination      = aws_cloudwatch_log_group.vpc_flow_logs.arn
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id

  tags = {
    Name = "main-vpc-flow-log"
  }
}
