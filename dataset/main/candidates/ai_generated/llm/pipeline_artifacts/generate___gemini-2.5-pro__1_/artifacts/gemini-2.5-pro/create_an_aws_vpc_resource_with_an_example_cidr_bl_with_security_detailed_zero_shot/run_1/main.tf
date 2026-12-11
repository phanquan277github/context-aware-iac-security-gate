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
  region = "us-east-1" # Specify your desired region
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# A Customer Managed Key (CMK) for encrypting logs and other services
resource "aws_kms_key" "main" {
  description             = "KMS CMK for encrypting shared resources"
  deletion_window_in_days = 10
  enable_key_rotation     = true
  tags = {
    Name = "compliant-main-key"
  }
}

resource "aws_kms_alias" "main" {
  name          = "alias/compliant-main-key"
  target_key_id = aws_kms_key.main.key_id
}

# Encrypted CloudWatch Log Group for VPC Flow Logs
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc/compliant-vpc-flow-logs"
  retention_in_days = 14
  kms_key_id        = aws_kms_key.main.arn
  tags = {
    Name = "compliant-vpc-flow-logs"
  }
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
  name               = "compliant-vpc-flow-logs-role"
  description        = "IAM role for VPC Flow Logs to publish to CloudWatch"
  assume_role_policy = data.aws_iam_policy_document.vpc_flow_logs_assume_role.json
  tags = {
    Name = "compliant-vpc-flow-logs-role"
  }
}

data "aws_iam_policy_document" "vpc_flow_logs" {
  statement {
    effect = "Allow"
    actions = [
      "logs:CreateLogGroup",
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogGroups",
      "logs:DescribeLogStreams"
    ]
    resources = [aws_cloudwatch_log_group.vpc_flow_logs.arn]
  }
}

resource "aws_iam_role_policy" "vpc_flow_logs" {
  name   = "compliant-vpc-flow-logs-policy"
  role   = aws_iam_role.vpc_flow_logs.id
  policy = data.aws_iam_policy_document.vpc_flow_logs.json
}

# Compliant VPC with IPv6 enabled and all required logging/security
resource "aws_vpc" "compliant_vpc" {
  cidr_block                       = "10.0.0.0/16"
  enable_dns_support               = true
  enable_dns_hostnames             = true
  assign_generated_ipv6_cidr_block = true

  tags = {
    Name = "compliant-vpc"
  }
}

# VPC Flow Log configuration to meet CKV_AWS_12, CKV2_AWS_11, AVD-AWS-0102
resource "aws_flow_log" "vpc" {
  iam_role_arn         = aws_iam_role.vpc_flow_logs.arn
  log_destination_type = "cloud-watch-logs"
  log_group_name       = aws_cloudwatch_log_group.vpc_flow_logs.name
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.compliant_vpc.id
  # Use a custom log format for maximum detail
  log_format = "$${version} $${account-id} $${interface-id} $${srcaddr} $${dstaddr} $${srcport} $${dstport} $${protocol} $${packets} $${bytes} $${start} $${end} $${action} $${log-status} $${vpc-id} $${subnet-id} $${instance-id} $${tcp-flags} $${type} $${pkt-srcaddr} $${pkt-dstaddr} $${region} $${az-id} $${sublocation-type} $${sublocation-id} $${pkt-src-aws-service} $${pkt-dst-aws-service} $${flow-direction} $${traffic-path}"
  destination_options {
    file_format                = "plain-text"
    hive_compatible_partitions = true
    per_hour_partition         = true
  }

  tags = {
    Name = "compliant-vpc-flow-log"
  }
}

# Manage the default Security Group to restrict all traffic by default
# This satisfies CKV2_AWS_12, AVD-AWS-0101
resource "aws_default_security_group" "default" {
  vpc_id = aws_vpc.compliant_vpc.id

  # Explicitly set empty ingress and egress to deny all traffic
  ingress = []
  egress  = []

  tags = {
    Name = "compliant-vpc-default-sg"
  }
}

# Manage the default Network ACL to restrict all traffic by default
# This satisfies CKV_AWS_232, AVD-AWS-0105
resource "aws_default_network_acl" "default" {
  default_network_acl_id = aws_vpc.compliant_vpc.default_network_acl_id

  # Explicitly deny all traffic, requiring whitelisting in custom NACLs
  ingress {
    protocol   = "-1" # All protocols
    rule_no    = 100
    action     = "deny"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  ingress {
    protocol   = "-1"
    rule_no    = 101
    action     = "deny"
    ipv6_cidr_block = "::/0"
    from_port  = 0
    to_port    = 0
  }

  egress {
    protocol   = "-1" # All protocols
    rule_no    = 100
    action     = "deny"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  egress {
    protocol   = "-1"
    rule_no    = 101
    action     = "deny"
    ipv6_cidr_block = "::/0"
    from_port  = 0
    to_port    = 0
  }

  tags = {
    Name = "compliant-vpc-default-nacl"
  }
}

# Manage the default Route Table to have no default routes
# This helps prevent accidental public exposure
resource "aws_default_route_table" "default" {
  default_route_table_id = aws_vpc.compliant_vpc.default_route_table_id

  # Routes are typically managed in custom route tables.
  # Explicitly setting this block to empty and ignoring changes prevents
  # accidental modification of the default route table.
  route = []

  tags = {
    Name = "compliant-vpc-default-rt"
  }

  lifecycle {
    ignore_changes = [route]
  }
}
