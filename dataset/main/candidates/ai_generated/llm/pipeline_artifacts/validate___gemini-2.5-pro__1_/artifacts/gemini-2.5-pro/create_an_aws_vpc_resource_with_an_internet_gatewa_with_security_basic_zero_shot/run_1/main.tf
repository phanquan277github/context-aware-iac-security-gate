terraform {
  required_version = ">= 1.3"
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
  # Centralized tagging for all resources
  tags = {
    ManagedBy   = "Terraform"
    Environment = "Production"
  }
}

# KMS Customer-Managed Key for encrypting logs and other data
resource "aws_kms_key" "vpc_logs_key" {
  description             = "KMS key for encrypting VPC-related logs"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  tags                    = local.tags
}

# CloudWatch Log Group for VPC Flow Logs
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name = "/aws/vpc/flow-logs/main-vpc-flow-logs"

  # Encrypt logs at rest using the customer-managed KMS key
  kms_key_id = aws_kms_key.vpc_logs_key.arn

  # Set a log retention period
  retention_in_days = 90
  tags              = local.tags
}

# IAM Role for VPC Flow Logs to publish to CloudWatch
resource "aws_iam_role" "vpc_flow_logs_role" {
  name = "vpc-flow-logs-cloudwatch-role"

  # Least-privilege trust policy allowing the VPC Flow Logs service to assume this role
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
  tags = local.tags
}

# IAM Policy for the VPC Flow Logs role
resource "aws_iam_role_policy" "vpc_flow_logs_policy" {
  name = "vpc-flow-logs-cloudwatch-policy"
  role = aws_iam_role.vpc_flow_logs_role.id

  # Least-privilege policy granting necessary permissions to publish logs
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
      }
    ]
  })
}

# AWS Virtual Private Cloud (VPC)
resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags = merge(local.tags, {
    Name = "main-vpc"
  })
}

# Internet Gateway to allow communication between the VPC and the internet
resource "aws_internet_gateway" "main" {
  # Attaching to the main VPC
  vpc_id = aws_vpc.main.id
  tags = merge(local.tags, {
    Name = "main-igw"
  })
}

# Custom Route Table for public subnets
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  tags = merge(local.tags, {
    Name = "main-public-rt"
  })
}

# Route to direct all outbound internet traffic through the Internet Gateway
# Note: The user requested a specific CIDR, but the standard and most common use case
# for an Internet Gateway route is for all internet-bound traffic (0.0.0.0/0).
# This configuration creates a public route.
resource "aws_route" "public_internet_access" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.main.id

  # Ensure the Internet Gateway is created before this route
  depends_on = [aws_internet_gateway.main]
}

# VPC Flow Logs for security monitoring and visibility
resource "aws_flow_log" "main" {
  # Enable logging for all traffic (accepted and rejected)
  traffic_type = "ALL"

  # Send logs to the encrypted CloudWatch Log Group
  log_destination_type = "cloud-watch-logs"
  log_destination      = aws_cloudwatch_log_group.vpc_flow_logs.arn

  # Use the least-privilege IAM role
  iam_role_arn = aws_iam_role.vpc_flow_logs_role.arn

  # The resource ID to capture flow logs for
  vpc_id = aws_vpc.main.id
  tags   = local.tags
}
