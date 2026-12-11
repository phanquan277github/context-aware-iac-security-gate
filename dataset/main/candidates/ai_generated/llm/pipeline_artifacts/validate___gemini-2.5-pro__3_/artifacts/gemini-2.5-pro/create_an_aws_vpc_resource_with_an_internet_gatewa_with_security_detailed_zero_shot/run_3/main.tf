terraform {
  required_version = ">= 1.5"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1" # Specify your desired AWS region

  default_tags {
    tags = {
      ManagedBy   = "Terraform"
      Environment = "Production"
      Compliance  = "Zero-Failure-Security"
    }
  }
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

locals {
  account_id = data.aws_caller_identity.current.account_id
  region     = data.aws_region.current.name
  tags = {
    Terraform   = "true"
    Project     = "SecureVPC"
    SecurityStd = "Checkov-Trivy-Pass"
  }
}

# KMS Customer Managed Key (CMK) for encrypting all logs
# CKV_AWS_1: Ensure KMS key rotation is enabled
# AVD-AWS-0063: Ensure KMS key has a deletion window
# CKV_AWS_49, AVD-AWS-0058: Avoid wildcard principals in KMS key policy
resource "aws_kms_key" "logging" {
  description             = "KMS CMK for encrypting logging resources"
  deletion_window_in_days = 10
  enable_key_rotation     = true
  tags                    = local.tags

  policy = jsonencode({
    Version = "2012-10-17",
    Id      = "kms-logging-policy",
    Statement = [
      {
        Sid    = "EnableIAMUserPermissions",
        Effect = "Allow",
        Principal = {
          AWS = "arn:aws:iam::${local.account_id}:root"
        },
        Action   = "kms:*",
        Resource = "*"
      },
    ]
  })
}

# CloudWatch Log Group for VPC Flow Logs
# CKV_AWS_158, AVD-AWS-0017: Ensure CloudWatch log groups are encrypted with a CMK
# AVD-AWS-0115: Set a retention period for log groups
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "secure-vpc-flow-logs"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.logging.arn
  tags              = local.tags
}

# IAM Role and Policy for VPC Flow Logs service
# CKV_AWS_61, CKV_AWS_62, CKV_AWS_63, AVD-AWS-0057, AVD-AWS-0059: Ensure least privilege
resource "aws_iam_role" "flow_logs" {
  name = "vpc-flow-logs-role"
  tags = local.tags

  assume_role_policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Action = "sts:AssumeRole",
        Effect = "Allow",
        Principal = {
          Service = "vpc-flow-logs.amazonaws.com"
        },
      },
    ]
  })
}

resource "aws_iam_role_policy" "flow_logs" {
  name = "vpc-flow-logs-policy"
  role = aws_iam_role.flow_logs.id

  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogGroups",
          "logs:DescribeLogStreams"
        ],
        Effect   = "Allow",
        Resource = "${aws_cloudwatch_log_group.vpc_flow_logs.arn}:*"
      },
    ]
  })
}

# Core VPC and Networking Resources
resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags                 = merge(local.tags, { Name = "main-vpc" })
}

# CKV2_AWS_12, AVD-AWS-0101: Manage the default security group to restrict all traffic
resource "aws_default_security_group" "main" {
  vpc_id = aws_vpc.main.id

  # No ingress or egress rules to ensure it's locked down by default
  ingress = []
  egress  = []

  tags = merge(local.tags, { Name = "default-sg-deny-all" })
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id
  tags   = merge(local.tags, { Name = "main-igw" })
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id
  tags   = merge(local.tags, { Name = "public-route-table" })
}

resource "aws_route" "public_internet_access" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.main.id

  # Adding a depends_on to ensure IGW is attached before route creation
  depends_on = [aws_internet_gateway.main]
}

# VPC Flow Logs to meet logging and monitoring requirements
# CKV_AWS_12, CKV2_AWS_11, AVD-AWS-0102: Ensure VPC Flow Logs are enabled
resource "aws_flow_log" "main" {
  iam_role_arn    = aws_iam_role.flow_logs.arn
  log_destination = aws_cloudwatch_log_group.vpc_flow_logs.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.main.id
  tags            = local.tags

  destination_options {
    file_format                = "plain-text"
    per_hour_partition         = true
    hive_compatible_partitions = false
  }
}
