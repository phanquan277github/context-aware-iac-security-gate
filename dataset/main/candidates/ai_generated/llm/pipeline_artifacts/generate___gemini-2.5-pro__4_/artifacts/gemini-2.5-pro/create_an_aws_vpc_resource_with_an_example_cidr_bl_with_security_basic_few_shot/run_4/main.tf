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
  description = "AWS region for the resources."
  type        = string
  default     = "us-east-1"
}

variable "environment_name" {
  description = "Name of the environment (e.g., prod, dev)."
  type        = string
  default     = "secure-vpc-env"
}

resource "aws_vpc" "main" {
  # Security Control: Using a private CIDR block for the VPC.
  cidr_block = "10.0.0.0/16"

  # Security Control: Enabling IPv6 for modern networking standards.
  assign_generated_ipv6_cidr_block = true

  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "${var.environment_name}-vpc"
  }
}

# Security Control: Customer-managed KMS key to encrypt VPC Flow Logs.
resource "aws_kms_key" "flow_logs_key" {
  description             = "KMS key for encrypting VPC Flow Logs"
  deletion_window_in_days = 7
  enable_key_rotation     = true

  tags = {
    Name = "${var.environment_name}-flow-logs-key"
  }
}

# Security Control: Encrypted CloudWatch Log Group for storing VPC Flow Logs.
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpcflowlogs/${var.environment_name}"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.flow_logs_key.arn

  tags = {
    Name = "${var.environment_name}-vpc-flow-logs-group"
  }
}

# Security Control: IAM role for VPC Flow Logs service with a trust policy.
resource "aws_iam_role" "vpc_flow_log_role" {
  name = "${var.environment_name}-vpc-flow-log-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Action = "sts:AssumeRole",
        Effect = "Allow",
        Principal = {
          Service = "vpc-flow-logs.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Name = "${var.environment_name}-vpc-flow-log-role"
  }
}

# Security Control: Least-privilege IAM policy for the Flow Logs role.
resource "aws_iam_policy" "vpc_flow_log_policy" {
  name   = "${var.environment_name}-vpc-flow-log-policy"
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
      }
    ]
  })

  tags = {
    Name = "${var.environment_name}-vpc-flow-log-policy"
  }
}

# Security Control: Attaching the least-privilege policy to the role.
resource "aws_iam_role_policy_attachment" "vpc_flow_log_attachment" {
  role       = aws_iam_role.vpc_flow_log_role.name
  policy_arn = aws_iam_policy.vpc_flow_log_policy.arn
}

# Security Control: Enabling VPC Flow Logs for network traffic monitoring.
resource "aws_flow_log" "vpc_flow_log" {
  iam_role_arn         = aws_iam_role.vpc_flow_log_role.arn
  log_destination_type = "cloud-watch-logs"
  log_group_name       = aws_cloudwatch_log_group.vpc_flow_logs.name
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id
  # Adding a dependency to ensure role and policy are attached before flow log creation
  depends_on = [aws_iam_role_policy_attachment.vpc_flow_log_attachment]

  tags = {
    Name = "${var.environment_name}-vpc-flow-log"
  }
}
