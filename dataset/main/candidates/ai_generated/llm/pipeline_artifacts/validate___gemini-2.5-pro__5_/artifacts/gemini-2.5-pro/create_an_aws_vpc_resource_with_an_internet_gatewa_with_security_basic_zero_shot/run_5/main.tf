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

# Tagging convention for all resources
locals {
  tags = {
    Terraform   = "true"
    Environment = "dev"
    Project     = "secure-vpc"
  }
}

#
# VPC and Networking
#

resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(
    local.tags,
    {
      Name = "main-vpc"
    }
  )
}

resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.main.id

  tags = merge(
    local.tags,
    {
      Name = "main-igw"
    }
  )
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  tags = merge(
    local.tags,
    {
      Name = "public-rt"
    }
  )
}

resource "aws_route" "public_internet_access" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0" # This route directs all non-local traffic to the Internet Gateway.
  gateway_id             = aws_internet_gateway.igw.id

  # This route enables outbound internet access. Subnets associated with this route table
  # are considered public. Do not place stateful resources like databases in these subnets.
}

#
# Security, Logging, and Monitoring
#

# KMS Customer-Managed Key (CMK) for encrypting logs at rest
resource "aws_kms_key" "flow_logs_key" {
  description             = "KMS key for encrypting VPC Flow Logs"
  enable_key_rotation     = true
  deletion_window_in_days = 7 # Use a value between 7 and 30

  tags = merge(
    local.tags,
    {
      Name = "vpc-flow-logs-key"
    }
  )
}

# CloudWatch Log Group for storing VPC Flow Logs
resource "aws_cloudwatch_log_group" "flow_logs" {
  name              = "/aws/vpc/flow-logs/${aws_vpc.main.id}"
  retention_in_days = 90 # Set a meaningful retention period for compliance
  kms_key_id        = aws_kms_key.flow_logs_key.arn

  tags = merge(
    local.tags,
    {
      Name = "vpc-flow-logs-group"
    }
  )
}

# IAM Role and Policy for VPC Flow Logs to publish to CloudWatch
resource "aws_iam_role" "flow_logs_role" {
  name = "vpc-flow-logs-role-${aws_vpc.main.id}"

  # Trust policy allowing the VPC Flow Logs service to assume this role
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

  tags = merge(
    local.tags,
    {
      Name = "vpc-flow-logs-role"
    }
  )
}

resource "aws_iam_policy" "flow_logs_policy" {
  name   = "vpc-flow-logs-policy-${aws_vpc.main.id}"
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          # Least-privilege actions required to publish logs
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogGroups",
          "logs:DescribeLogStreams"
        ]
        Effect   = "Allow"
        Resource = "${aws_cloudwatch_log_group.flow_logs.arn}:*"
      },
    ]
  })

  tags = merge(
    local.tags,
    {
      Name = "vpc-flow-logs-policy"
    }
  )
}

resource "aws_iam_role_policy_attachment" "flow_logs_attach" {
  role       = aws_iam_role.flow_logs_role.name
  policy_arn = aws_iam_policy.flow_logs_policy.arn
}

# Enable VPC Flow Logs for comprehensive traffic monitoring
resource "aws_flow_log" "main" {
  # Ensures IAM role is ready before attempting to create the flow log
  depends_on = [aws_iam_role_policy_attachment.flow_logs_attach]

  log_destination      = aws_cloudwatch_log_group.flow_logs.arn
  log_destination_type = "cloud-watch-logs"
  iam_role_arn         = aws_iam_role.flow_logs_role.arn
  traffic_type         = "ALL" # Capture both accepted and rejected traffic for security analysis
  vpc_id               = aws_vpc.main.id

  tags = merge(
    local.tags,
    {
      Name = "main-vpc-flow-log"
    }
  )
}
