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
  region = "us-east-1" # Specify your desired AWS region
}

locals {
  project_name = "secure-vpc-nacl"
  common_tags = {
    Project   = local.project_name
    ManagedBy = "Terraform"
  }
}

# KMS Customer-Managed Key for encrypting logs
resource "aws_kms_key" "log_encryption_key" {
  description             = "KMS key for encrypting CloudWatch logs"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  tags                    = local.common_tags
}

resource "aws_kms_alias" "log_encryption_key_alias" {
  name          = "alias/${local.project_name}-log-key"
  target_key_id = aws_kms_key.log_encryption_key.key_id
}

# CloudWatch Log Group for VPC Flow Logs
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpcflow/${local.project_name}"
  retention_in_days = 90 # Set a log retention policy
  kms_key_id        = aws_kms_key.log_encryption_key.arn
  tags              = local.common_tags
}

# IAM Role and Policy for VPC Flow Logs to publish to CloudWatch
resource "aws_iam_role" "vpc_flow_logs_role" {
  name = "${local.project_name}-flow-logs-role"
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
  tags = local.common_tags
}

resource "aws_iam_role_policy" "vpc_flow_logs_policy" {
  name = "${local.project_name}-flow-logs-policy"
  role = aws_iam_role.vpc_flow_logs_role.id
  # Least-privilege policy allowing only necessary actions
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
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

# Creates a Virtual Private Cloud (VPC)
resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(
    local.common_tags,
    {
      Name = "${local.project_name}-vpc"
    }
  )
}

# Enable VPC Flow Logs for detailed network traffic monitoring
resource "aws_flow_log" "main" {
  iam_role_arn         = aws_iam_role.vpc_flow_logs_role.arn
  log_destination_type = "cloud-watch-logs"
  log_group_name       = aws_cloudwatch_log_group.vpc_flow_logs.name
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id
  tags                 = local.common_tags

  # Ensure log delivery role is ready before creating flow logs
  depends_on = [aws_iam_role_policy.vpc_flow_logs_policy]
}

# Creates a Network Access Control List (NACL) for the VPC
resource "aws_network_acl" "main" {
  vpc_id = aws_vpc.main.id

  tags = merge(
    local.common_tags,
    {
      Name = "${local.project_name}-nacl"
    }
  )
}

# Ingress rule: Allow inbound TCP traffic on port 80 from a specific CIDR
resource "aws_network_acl_rule" "allow_inbound_http" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  egress         = false
  protocol       = "tcp" # Protocol number for TCP is 6
  rule_action    = "allow"
  cidr_block     = "10.3.0.0/18"
  from_port      = 80
  to_port        = 80
}

# Egress rule: Allow outbound TCP traffic on port 443 to a specific CIDR
resource "aws_network_acl_rule" "allow_outbound_https" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  egress         = true
  protocol       = "tcp" # Protocol number for TCP is 6
  rule_action    = "allow"
  cidr_block     = "10.3.0.0/18"
  from_port      = 443
  to_port        = 443
}

# Note: Custom NACLs have an implicit deny for any traffic that doesn't match an explicit allow rule.
# This configuration denies all other ingress and egress traffic, adhering to least-privilege principles.
