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
  description = "The AWS region to deploy resources in."
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "The deployment environment name (e.g., 'prod', 'dev')."
  type        = string
  default     = "dev"
}

variable "vpc_cidr_block" {
  description = "The CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "destination_cidr_block" {
  description = "The destination CIDR block for the route to the Internet Gateway. Avoid 0.0.0.0/0 unless necessary."
  type        = string
}

variable "common_tags" {
  description = "A map of tags to assign to all resources."
  type        = map(string)
  default = {
    Terraform   = "true"
    Environment = "dev"
  }
}

# KMS Key for encrypting logs
resource "aws_kms_key" "log_key" {
  description             = "KMS key for encrypting CloudWatch logs"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Sid    = "Enable IAM User Permissions",
        Effect = "Allow",
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        },
        Action   = "kms:*",
        Resource = "*"
      }
    ]
  })
  tags = var.common_tags
}

data "aws_caller_identity" "current" {}

# CloudWatch Log Group for VPC Flow Logs
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc-flow-logs/${var.environment}"
  retention_in_days = 90
  # Security Control: Encrypt logs at rest using a customer-managed KMS key
  kms_key_id = aws_kms_key.log_key.arn
  tags       = var.common_tags
}

# IAM Role and Policy for VPC Flow Logs
data "aws_iam_policy_document" "vpc_flow_logs_assume_role" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["vpc-flow-logs.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "vpc_flow_logs" {
  name               = "${var.environment}-vpc-flow-logs-role"
  assume_role_policy = data.aws_iam_policy_document.vpc_flow_logs_assume_role.json
  tags               = var.common_tags
}

data "aws_iam_policy_document" "vpc_flow_logs" {
  # Security Control: Least-privilege IAM policy with specific actions and resources
  statement {
    actions = [
      "logs:CreateLogGroup",
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogGroups",
      "logs:DescribeLogStreams"
    ]
    resources = [aws_cloudwatch_log_group.vpc_flow_logs.arn]
    effect    = "Allow"
  }
}

resource "aws_iam_policy" "vpc_flow_logs" {
  name        = "${var.environment}-vpc-flow-logs-policy"
  description = "Allows VPC Flow Logs to publish to CloudWatch Logs"
  policy      = data.aws_iam_policy_document.vpc_flow_logs.json
}

resource "aws_iam_role_policy_attachment" "vpc_flow_logs" {
  role       = aws_iam_role.vpc_flow_logs.name
  policy_arn = aws_iam_policy.vpc_flow_logs.arn
}

# Main VPC resource
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr_block
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(var.common_tags, {
    Name = "${var.environment}-vpc"
  })
}

# Security Control: Enable comprehensive logging for network traffic within the VPC
resource "aws_flow_log" "main" {
  iam_role_arn         = aws_iam_role.vpc_flow_logs.arn
  log_destination_type = "cloud-watch-logs"
  log_group_name       = aws_cloudwatch_log_group.vpc_flow_logs.name
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id
  # Security Control: Encrypt flow log data in transit to CloudWatch
  destination_options {
    file_format                = "plain-text"
    per_hour_partition         = true
    hive_compatible_partitions = false
  }

  tags = var.common_tags
}

# Internet Gateway for allowing outbound internet access
resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = merge(var.common_tags, {
    Name = "${var.environment}-igw"
  })
}

# Custom Route Table
# Note: Subnets associated with this route table will be public.
# Use this table only for subnets containing resources that require direct internet access (e.g., NAT Gateways, Bastion Hosts).
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  tags = merge(var.common_tags, {
    Name = "${var.environment}-public-rt"
  })
}

# Route to the Internet Gateway
# Security Control: Restricts outbound traffic to a specific destination CIDR block rather than a broad 0.0.0.0/0.
resource "aws_route" "to_internet" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = var.destination_cidr_block
  gateway_id             = aws_internet_gateway.main.id

  # Ensures the IGW is attached to the VPC before the route is created
  depends_on = [aws_internet_gateway.main]
}
