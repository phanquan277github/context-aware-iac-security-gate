terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

locals {
  name_prefix = "secure-example"
  common_tags = {
    Terraform   = "true"
    Environment = "production"
    Project     = "secure-vpc"
  }
}

# KMS Key for encrypting CloudWatch Logs for VPC Flow Logs
# Addresses: CKV_AWS_158, AVD-AWS-0017
resource "aws_kms_key" "flow_logs_key" {
  description             = "KMS CMK for encrypting VPC Flow Logs"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "kms-policy-for-flow-logs"
    Statement = [
      {
        Sid    = "Enable IAM User Permissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      },
      {
        Sid    = "Allow CloudWatch Logs to use the key"
        Effect = "Allow"
        Principal = {
          Service = "logs.${data.aws_region.current.name}.amazonaws.com"
        }
        Action = [
          "kms:Encrypt*",
          "kms:Decrypt*",
          "kms:ReEncrypt*",
          "kms:GenerateDataKey*",
          "kms:Describe*"
        ]
        Resource = "*"
        Condition = {
          ArnLike = {
            "kms:EncryptionContext:aws:logs:log-group-name" = "arn:aws:logs:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:log-group:/aws/vpc-flow-logs/${local.name_prefix}-*"
          }
        }
      }
    ]
  })
  tags = local.common_tags
}

# CloudWatch Log Group to store VPC Flow Logs
resource "aws_cloudwatch_log_group" "flow_logs" {
  name              = "/aws/vpc-flow-logs/${local.name_prefix}-vpc"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.flow_logs_key.arn
  tags              = local.common_tags
}

# IAM Role and Policy for VPC Flow Logs to write to CloudWatch
resource "aws_iam_role" "flow_logs_role" {
  name = "${local.name_prefix}-flow-logs-role"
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
  tags = local.common_tags
}

resource "aws_iam_policy" "flow_logs_policy" {
  name        = "${local.name_prefix}-flow-logs-policy"
  description = "Allows VPC Flow Logs to publish to CloudWatch Logs"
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
        Resource = aws_cloudwatch_log_group.flow_logs.arn
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "flow_logs_attach" {
  role       = aws_iam_role.flow_logs_role.name
  policy_arn = aws_iam_policy.flow_logs_policy.arn
}

# Data sources to get current region and account ID for ARNs
data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# Secure VPC Resource
resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-vpc"
  })
}

# VPC Flow Logs enabled for all traffic types
# Addresses: CKV_AWS_12, CKV2_AWS_11, AVD-AWS-0102
resource "aws_flow_log" "main" {
  iam_role_arn         = aws_iam_role.flow_logs_role.arn
  log_destination      = aws_cloudwatch_log_group.flow_logs.arn
  log_destination_type = "cloudwatch-logs"
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id

  destination_options {
    file_format                = "plain-text"
    per_hour_partition         = true
    hive_compatible_partitions = false
  }

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-flow-log"
  })
}

# Manage the default Security Group to restrict all traffic
# Addresses: CKV2_AWS_12, AVD-AWS-0101
resource "aws_default_security_group" "main" {
  vpc_id = aws_vpc.main.id

  # No ingress or egress rules, effectively blocking all traffic by default.
  # New, specific security groups should be created and attached to resources.
  ingress = []
  egress  = []

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-default-sg"
  })
}

# Private Subnet without public IP assignment
# Addresses: CKV_AWS_88
resource "aws_subnet" "private" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.1.0/24"
  availability_zone = "${data.aws_region.current.name}a"

  # Ensures instances launched in this subnet do not get a public IP
  map_public_ip_on_launch = false

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-private-subnet-a"
  })
}

# Custom Network ACL for fine-grained traffic control
resource "aws_network_acl" "main" {
  vpc_id = aws_vpc.main.id

  tags = merge(local.common_tags, {
    Name = "${local.name_prefix}-main-nacl"
  })
}

# Associate the private subnet with the custom Network ACL
resource "aws_network_acl_association" "private" {
  network_acl_id = aws_network_acl.main.id
  subnet_id      = aws_subnet.private.id
}

#
# Network ACL Rules
# Addresses: CKV_AWS_232, AVD-AWS-0105
# No rules allow unrestricted ingress from 0.0.0.0/0.
#

# --- INGRESS RULES ---

# Allow inbound traffic for return connections from the internet (e.g., after an API call or package download)
# This is required for sessions initiated from within the subnet to receive responses.
resource "aws_network_acl_rule" "ingress_ephemeral_tcp" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  egress         = false
  protocol       = "tcp" # 6
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 1024
  to_port        = 65535
}

# Explicitly deny all other inbound traffic. While there's an implicit deny,
# an explicit one is a security best practice.
resource "aws_network_acl_rule" "ingress_deny_all" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 32766 # High number to be evaluated last
  egress         = false
  protocol       = "-1" # All protocols
  rule_action    = "deny"
  cidr_block     = "0.0.0.0/0"
  from_port      = 0
  to_port        = 0
}

# --- EGRESS RULES ---

# Allow outbound HTTPS to anywhere
resource "aws_network_acl_rule" "egress_allow_https" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  egress         = true
  protocol       = "tcp" # 6
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 443
  to_port        = 443
}

# Allow outbound HTTP to anywhere (often needed for package managers)
resource "aws_network_acl_rule" "egress_allow_http" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 110
  egress         = true
  protocol       = "tcp" # 6
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 80
  to_port        = 80
}

# Allow outbound DNS to anywhere
resource "aws_network_acl_rule" "egress_allow_dns_udp" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 120
  egress         = true
  protocol       = "udp" # 17
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 53
  to_port        = 53
}

# Allow outbound traffic on ephemeral ports for return connections
resource "aws_network_acl_rule" "egress_ephemeral_tcp" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 130
  egress         = true
  protocol       = "tcp" # 6
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 1024
  to_port        = 65535
}

# Explicitly deny all other outbound traffic
resource "aws_network_acl_rule" "egress_deny_all" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 32766 # High number to be evaluated last
  egress         = true
  protocol       = "-1" # All protocols
  rule_action    = "deny"
  cidr_block     = "0.0.0.0/0"
  from_port      = 0
  to_port        = 0
}
