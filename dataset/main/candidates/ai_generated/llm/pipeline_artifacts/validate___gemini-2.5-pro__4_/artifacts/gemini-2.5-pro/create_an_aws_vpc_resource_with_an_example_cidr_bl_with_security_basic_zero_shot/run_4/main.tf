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

#
# KMS Key for encrypting VPC Flow Logs in CloudWatch
#
resource "aws_kms_key" "flow_logs_key" {
  description             = "KMS key for encrypting VPC Flow Logs"
  deletion_window_in_days = 7
  enable_key_rotation     = true

  tags = {
    Name      = "vpc-flow-logs-key"
    ManagedBy = "Terraform"
  }
}

#
# CloudWatch Log Group for VPC Flow Logs
#
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "vpc-flow-logs"
  retention_in_days = 90 # Set a log retention period as per compliance requirements

  # Security Control: Encrypt logs at rest using a customer-managed KMS key
  kms_key_id = aws_kms_key.flow_logs_key.arn

  tags = {
    Name      = "vpc-flow-logs"
    ManagedBy = "Terraform"
  }
}

#
# IAM Role and Policy for VPC Flow Logs to publish to CloudWatch
#
resource "aws_iam_role" "flow_logs_role" {
  name = "vpc-flow-logs-role"

  # Security Control: Least-privilege IAM role for VPC Flow Logs service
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
    Name      = "vpc-flow-logs-role"
    ManagedBy = "Terraform"
  }
}

resource "aws_iam_policy" "flow_logs_policy" {
  name = "vpc-flow-logs-policy"

  # Security Control: Least-privilege IAM policy granting only necessary permissions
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
        Resource = aws_cloudwatch_log_group.vpc_flow_logs.arn
      },
    ]
  })
}

resource "aws_iam_role_policy_attachment" "flow_logs_attachment" {
  role       = aws_iam_role.flow_logs_role.name
  policy_arn = aws_iam_policy.flow_logs_policy.arn
}

#
# AWS Virtual Private Cloud (VPC)
#
resource "aws_vpc" "main" {
  cidr_block = "10.0.0.0/16"

  # Security Control: Enable IPv6 for future compatibility and potential security benefits
  assign_generated_ipv6_cidr_block = true

  # Common best practices for VPC DNS settings
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name      = "main-vpc"
    ManagedBy = "Terraform"
  }
}

#
# VPC Flow Log to capture all network traffic for security monitoring and analysis
#
resource "aws_flow_log" "main" {
  # Security Control: Enable VPC Flow Logs for all traffic
  traffic_type = "ALL"
  vpc_id       = aws_vpc.main.id

  # Security Control: Deliver logs to an encrypted CloudWatch Log Group
  log_destination_type = "cloud-watch-logs"
  log_destination      = aws_cloudwatch_log_group.vpc_flow_logs.arn
  iam_role_arn         = aws_iam_role.flow_logs_role.arn

  tags = {
    Name      = "main-vpc-flow-log"
    ManagedBy = "Terraform"
  }

  depends_on = [aws_iam_role_policy_attachment.flow_logs_attachment]
}
