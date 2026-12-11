terraform {
  required_version = ">= 1.5.0"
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
  project_name = "secure-vpc-egress"
  common_tags = {
    Project     = local.project_name
    ManagedBy   = "Terraform"
    Environment = "Production"
  }
}

# KMS Key for encrypting all logs
resource "aws_kms_key" "logging_key" {
  description             = "KMS CMK for encrypting log data for ${local.project_name}"
  enable_key_rotation     = true
  deletion_window_in_days = 7
  tags                    = local.common_tags
}

# CloudWatch Log Group for VPC Flow Logs
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc-flow-logs/${local.project_name}"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.logging_key.arn
  tags              = local.common_tags
}

# IAM Role for VPC Flow Logs to publish to CloudWatch
data "aws_iam_policy_document" "flow_logs_assume_role" {
  statement {
    principals {
      type        = "Service"
      identifiers = ["vpc-flow-logs.amazonaws.com"]
    }
    actions = ["sts:AssumeRole"]
  }
}

resource "aws_iam_role" "flow_logs" {
  name               = "${local.project_name}-flow-logs-role"
  assume_role_policy = data.aws_iam_policy_document.flow_logs_assume_role.json
  description        = "IAM role for VPC Flow Logs to publish logs to CloudWatch for ${local.project_name}"
  tags               = local.common_tags
}

data "aws_iam_policy_document" "flow_logs_permissions" {
  statement {
    actions = [
      "logs:CreateLogGroup",
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogGroups",
      "logs:DescribeLogStreams",
    ]
    resources = ["${aws_cloudwatch_log_group.vpc_flow_logs.arn}:*"]
    effect    = "Allow"
  }
}

resource "aws_iam_role_policy" "flow_logs" {
  name   = "${local.project_name}-flow-logs-policy"
  role   = aws_iam_role.flow_logs.id
  policy = data.aws_iam_policy_document.flow_logs_permissions.json
}

# Secure VPC with assigned IPv6 CIDR
resource "aws_vpc" "main" {
  cidr_block                       = "10.0.0.0/16"
  assign_generated_ipv6_cidr_block = true
  enable_dns_support               = true
  enable_dns_hostnames             = true

  tags = merge(
    local.common_tags,
    {
      Name = "${local.project_name}-vpc"
    }
  )
}

# Egress-Only Internet Gateway attached to the VPC
resource "aws_egress_only_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = merge(
    local.common_tags,
    {
      Name = "${local.project_name}-eoigw"
    }
  )
}

# VPC Flow Log to capture all traffic
resource "aws_flow_log" "main" {
  iam_role_arn         = aws_iam_role.flow_logs.arn
  log_destination_type = "cloud-watch-logs"
  log_group_name       = aws_cloudwatch_log_group.vpc_flow_logs.name
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id
  max_aggregation_interval = 60

  tags = merge(
    local.common_tags,
    {
      Name = "${local.project_name}-vpc-flow-log"
    }
  )
}

# Secure the default security group by removing all rules
resource "aws_default_security_group" "main" {
  vpc_id = aws_vpc.main.id

  # Setting ingress and egress to empty lists removes all rules
  ingress = []
  egress  = []

  tags = merge(
    local.common_tags,
    {
      Name = "${local.project_name}-default-sg"
    }
  )
}

# Secure the default network ACL by explicitly denying all traffic
resource "aws_default_network_acl" "main" {
  default_network_acl_id = aws_vpc.main.default_network_acl_id

  # Explicitly deny all inbound traffic. The default rule is an implicit deny,
  # but some checkers look for an explicit rule.
  ingress {
    protocol   = "-1" # all protocols
    rule_no    = 100
    action     = "deny"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  ingress {
    protocol   = "-1" # all protocols
    rule_no    = 101
    action     = "deny"
    ipv6_cidr_block = "::/0"
    from_port  = 0
    to_port    = 0
  }

  # Explicitly deny all outbound traffic.
  egress {
    protocol   = "-1" # all protocols
    rule_no    = 100
    action     = "deny"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  egress {
    protocol   = "-1" # all protocols
    rule_no    = 101
    action     = "deny"
    ipv6_cidr_block = "::/0"
    from_port  = 0
    to_port    = 0
  }

  tags = merge(
    local.common_tags,
    {
      Name = "${local.project_name}-default-nacl"
    }
  )
}
