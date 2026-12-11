# Terraform and AWS Provider configuration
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
# KMS Customer Managed Key (CMK) for encrypting logs
# Using a CMK provides more granular control and auditing over a default AWS-managed key.
#
resource "aws_kms_key" "logging_key" {
  description             = "KMS key for encrypting VPC Flow Logs"
  deletion_window_in_days = 10
  enable_key_rotation     = true # Security Best Practice: Enable automatic key rotation

  tags = {
    Name        = "vpc-flow-logs-key"
    ManagedBy   = "Terraform"
    Environment = "Example"
  }
}

#
# CloudWatch Log Group for VPC Flow Logs
# Storing flow logs is critical for network monitoring, troubleshooting, and security analysis.
#
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "example-vpc-flow-logs"
  retention_in_days = 90 # Security Best Practice: Retain logs for a defined period
  kms_key_id        = aws_kms_key.logging_key.arn # Security Best Practice: Encrypt logs at rest with a CMK

  tags = {
    Name        = "example-vpc-flow-logs"
    ManagedBy   = "Terraform"
    Environment = "Example"
  }
}

#
# IAM Role and Policy for VPC Flow Logs
# This follows the principle of least privilege, granting only the necessary permissions
# for the Flow Logs service to write to the designated CloudWatch Log Group.
#
resource "aws_iam_role" "vpc_flow_logs_role" {
  name = "vpc-flow-logs-role"

  # Trust policy allowing the VPC Flow Logs service to assume this role
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect    = "Allow"
        Principal = {
          Service = "vpc-flow-logs.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      },
    ]
  })

  tags = {
    Name        = "vpc-flow-logs-role"
    ManagedBy   = "Terraform"
    Environment = "Example"
  }
}

resource "aws_iam_policy" "vpc_flow_logs_policy" {
  name        = "vpc-flow-logs-policy"
  description = "Allows VPC Flow Logs to publish to a specific CloudWatch Log Group"

  # Least-privilege policy granting only the required permissions
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogStreams"
        ]
        Effect   = "Allow"
        Resource = aws_cloudwatch_log_group.vpc_flow_logs.arn
      },
    ]
  })
}

resource "aws_iam_role_policy_attachment" "vpc_flow_logs_attachment" {
  role       = aws_iam_role.vpc_flow_logs_role.name
  policy_arn = aws_iam_policy.vpc_flow_logs_policy.arn
}

#
# AWS VPC (Virtual Private Cloud)
# This is the foundational network component.
#
resource "aws_vpc" "main" {
  # This is a private, non-routable CIDR block for the VPC's internal IPv4 addresses.
  cidr_block = "10.0.0.0/16"

  # Security Best Practice: Enabling IPv6 where supported.
  # AWS will assign a /56 CIDR block from its GUA range.
  assign_generated_ipv6_cidr_block = true

  # DNS settings are required for many AWS services to resolve internal hostnames.
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name        = "example-vpc"
    ManagedBy   = "Terraform"
    Environment = "Example"
  }
}

#
# VPC Flow Log Configuration
# Captures IP traffic information for a VPC and sends it to CloudWatch Logs.
#
resource "aws_flow_log" "main_vpc" {
  # Security Best Practice: Enable flow logging on the VPC.
  iam_role_arn    = aws_iam_role.vpc_flow_logs_role.arn
  log_destination = aws_cloudwatch_log_group.vpc_flow_logs.arn
  traffic_type    = "ALL" # Capture all traffic (accepted and rejected)
  vpc_id          = aws_vpc.main.id

  # Defines the fields to be included in the flow log record.
  # This custom format includes useful details for security analysis.
  log_format = "$${version} $${vpc-id} $${subnet-id} $${instance-id} $${interface-id} $${account-id} $${type} $${srcaddr} $${dstaddr} $${srcport} $${dstport} $${pkt-srcaddr} $${pkt-dstaddr} $${protocol} $${bytes} $${packets} $${action} $${log-status} $${start} $${end}"

  tags = {
    Name        = "example-vpc-flow-log"
    ManagedBy   = "Terraform"
    Environment = "Example"
  }

  depends_on = [aws_iam_role_policy_attachment.vpc_flow_logs_attachment]
}
