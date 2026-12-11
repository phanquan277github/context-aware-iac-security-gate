terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

locals {
  project_name = "secure-vpc-example"
  tags = {
    Project   = local.project_name
    ManagedBy = "Terraform"
  }
}

# KMS Key for encrypting logs
resource "aws_kms_key" "logs" {
  description             = "KMS key for encrypting all logs"
  is_enabled              = true
  enable_key_rotation     = true
  deletion_window_in_days = 7 # Use a value between 7 and 30. For production, 30 is recommended.

  tags = local.tags
}

# CloudWatch Log Group for VPC Flow Logs
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc/${local.project_name}-flow-logs"
  retention_in_days = 365
  kms_key_id        = aws_kms_key.logs.arn

  tags = local.tags
}

# IAM resources for VPC Flow Logs
data "aws_iam_policy_document" "assume_role" {
  statement {
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["vpc-flow-logs.amazonaws.com"]
    }

    actions = ["sts:AssumeRole"]
  }
}

resource "aws_iam_role" "vpc_flow_logs" {
  name               = "${local.project_name}-flow-logs-role"
  assume_role_policy = data.aws_iam_policy_document.assume_role.json
  description        = "IAM Role for VPC Flow Logs to CloudWatch"

  tags = local.tags
}

data "aws_iam_policy_document" "vpc_flow_logs" {
  statement {
    effect = "Allow"
    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogStreams"
    ]
    resources = [aws_cloudwatch_log_group.vpc_flow_logs.arn]
  }
}

resource "aws_iam_role_policy" "vpc_flow_logs" {
  name   = "${local.project_name}-flow-logs-policy"
  role   = aws_iam_role.vpc_flow_logs.id
  policy = data.aws_iam_policy_document.vpc_flow_logs.json
}

# The secure VPC
resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  # Enable IPv6
  assign_generated_ipv6_cidr_block = true

  tags = merge(local.tags, {
    Name = "${local.project_name}-vpc"
  })
}

# VPC Flow Logs configuration
resource "aws_flow_log" "main" {
  iam_role_arn         = aws_iam_role.vpc_flow_logs.arn
  log_destination      = aws_cloudwatch_log_group.vpc_flow_logs.arn
  log_destination_type = "cloudwatch-logs"
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id

  # Delivers logs in one-minute intervals.
  max_aggregation_interval = 60

  tags = local.tags
}

# Restrict the default Security Group to deny all traffic
resource "aws_default_security_group" "main" {
  vpc_id = aws_vpc.main.id

  # Explicitly setting empty ingress/egress blocks removes the default rules
  # and ensures no traffic is allowed by default.
  ingress = []
  egress  = []

  tags = merge(local.tags, {
    Name = "${local.project_name}-default-sg"
  })
}

# Restrict the default Network ACL to deny all traffic
resource "aws_default_network_acl" "main" {
  default_network_acl_id = aws_vpc.main.default_network_acl_id

  # Explicitly deny all inbound traffic
  ingress {
    protocol   = "-1" # all
    rule_no    = 100
    action     = "deny"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  ingress {
    protocol   = "-1" # all
    rule_no    = 101
    action     = "deny"
    ipv6_cidr_block = "::/0"
    from_port  = 0
    to_port    = 0
  }

  # Explicitly deny all outbound traffic
  egress {
    protocol   = "-1" # all
    rule_no    = 100
    action     = "deny"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  egress {
    protocol   = "-1" # all
    rule_no    = 101
    action     = "deny"
    ipv6_cidr_block = "::/0"
    from_port  = 0
    to_port    = 0
  }

  tags = merge(local.tags, {
    Name = "${local.project_name}-default-nacl"
  })
}
