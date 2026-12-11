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
  region = "us-east-1"
}

# Tagging convention for all resources
locals {
  tags = {
    Terraform   = "true"
    Environment = "production"
    ManagedBy   = "Terraform-Security-Generator"
  }
}

# --- VPC ---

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

# --- Network ACL ---

resource "aws_network_acl" "main" {
  vpc_id = aws_vpc.main.id

  tags = merge(
    local.tags,
    {
      Name = "main-nacl"
    }
  )
}

# Ingress Rule: Allow inbound HTTP traffic from a specific subnet
resource "aws_network_acl_rule" "inbound_http" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  protocol       = "tcp" # Protocol 6
  rule_action    = "allow"
  egress         = false
  cidr_block     = "10.3.0.0/18"
  from_port      = 80
  to_port        = 80
}

# Egress Rule: Allow outbound HTTPS traffic to a specific subnet
resource "aws_network_acl_rule" "outbound_https" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  protocol       = "tcp" # Protocol 6
  rule_action    = "allow"
  egress         = true
  cidr_block     = "10.3.0.0/18"
  from_port      = 443
  to_port        = 443
}

# --- Logging and Monitoring ---

# CloudWatch Log Group for VPC Flow Logs
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc/flow-logs/${aws_vpc.main.id}"
  retention_in_days = 90 # Security best practice: retain logs for a defined period

  tags = merge(
    local.tags,
    {
      Name = "vpc-flow-logs-group"
    }
  )
}

# IAM Role for VPC Flow Logs to publish to CloudWatch
resource "aws_iam_role" "flow_logs" {
  name               = "vpc-flow-logs-role-${aws_vpc.main.id}"
  assume_role_policy = data.aws_iam_policy_document.flow_logs_assume_role.json

  tags = merge(
    local.tags,
    {
      Name = "vpc-flow-logs-role"
    }
  )
}

data "aws_iam_policy_document" "flow_logs_assume_role" {
  statement {
    principals {
      type        = "Service"
      identifiers = ["vpc-flow-logs.amazonaws.com"]
    }
    actions = ["sts:AssumeRole"]
  }
}

# IAM Policy to allow the role to create and write log streams
resource "aws_iam_role_policy" "flow_logs" {
  name   = "vpc-flow-logs-policy"
  role   = aws_iam_role.flow_logs.id
  policy = data.aws_iam_policy_document.flow_logs_policy.json
}

data "aws_iam_policy_document" "flow_logs_policy" {
  statement {
    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogStreams"
    ]
    resources = ["${aws_cloudwatch_log_group.vpc_flow_logs.arn}:*"]
    effect    = "Allow"
  }
}

# Enable VPC Flow Logs for the VPC
resource "aws_flow_log" "main" {
  iam_role_arn    = aws_iam_role.flow_logs.arn
  log_destination = aws_cloudwatch_log_group.vpc_flow_logs.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.main.id

  # Security best practice: Log all traffic for comprehensive monitoring
  tags = merge(
    local.tags,
    {
      Name = "main-vpc-flow-log"
    }
  )
}
