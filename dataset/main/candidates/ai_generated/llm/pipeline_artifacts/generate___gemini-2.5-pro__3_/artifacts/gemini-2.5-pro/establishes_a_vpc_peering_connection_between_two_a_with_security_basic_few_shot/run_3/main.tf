terraform {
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
  peer_vpc_cidr = "10.0.0.0/24"
  base_vpc_cidr = "10.1.0.0/24"
  common_tags = {
    pike = "permissions"
  }
}

# --- KMS Key for Encrypting CloudWatch Logs ---
resource "aws_kms_key" "flow_logs_key" {
  description             = "KMS key for encrypting VPC Flow Logs"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  tags                    = local.common_tags
}

# --- Requester VPC ("peer") ---
resource "aws_vpc" "peer" {
  cidr_block           = local.peer_vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(local.common_tags, {
    Name = "peer"
  })
}

# --- Accepter VPC ("base") ---
resource "aws_vpc" "base" {
  cidr_block           = local.base_vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(local.common_tags, {
    Name = "base"
  })
}

# --- VPC Peering Connection ---
resource "aws_vpc_peering_connection" "pike" {
  peer_vpc_id = aws_vpc.peer.id
  vpc_id      = aws_vpc.base.id
  auto_accept = true # Automatically accept the peering connection for simplicity in a single configuration

  tags = merge(local.common_tags, {
    Name = "pike"
  })
}

# --- Routing for Requester VPC ("peer") ---
resource "aws_route" "peer_to_base" {
  route_table_id            = aws_vpc.peer.main_route_table_id
  destination_cidr_block    = aws_vpc.base.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}

# --- Routing for Accepter VPC ("base") ---
resource "aws_route" "base_to_peer" {
  route_table_id            = aws_vpc.base.main_route_table_id
  destination_cidr_block    = aws_vpc.peer.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}

# --- Security Control: IAM for Flow Logs ---
data "aws_iam_policy_document" "flow_logs_assume_role" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["vpc-flow-logs.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "flow_logs_role" {
  name               = "vpc-flow-logs-role"
  assume_role_policy = data.aws_iam_policy_document.flow_logs_assume_role.json
  tags               = local.common_tags
}

data "aws_iam_policy_document" "flow_logs_policy" {
  # Least-privilege policy for VPC Flow Logs to write to CloudWatch
  statement {
    actions = [
      "logs:CreateLogGroup",
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogGroups",
      "logs:DescribeLogStreams"
    ]
    effect    = "Allow"
    resources = ["arn:aws:logs:*:*:log-group:*"] # Limited to log-group actions
  }
}

resource "aws_iam_role_policy" "flow_logs_policy" {
  name   = "vpc-flow-logs-policy"
  role   = aws_iam_role.flow_logs_role.id
  policy = data.aws_iam_policy_document.flow_logs_policy.json
}

# --- Security Control: Encrypted Flow Logs for "peer" VPC ---
resource "aws_cloudwatch_log_group" "peer_vpc_flow_logs" {
  name              = "/aws/vpc-flow-logs/peer-vpc"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.flow_logs_key.arn # Encryption at rest for logs
  tags              = local.common_tags
}

resource "aws_flow_log" "peer_vpc" {
  iam_role_arn         = aws_iam_role.flow_logs_role.arn
  log_destination_type = "cloud-watch-logs"
  log_group_name       = aws_cloudwatch_log_group.peer_vpc_flow_logs.name
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.peer.id

  tags = merge(local.common_tags, {
    Name = "peer-vpc-flow-log"
  })

  depends_on = [aws_iam_role_policy.flow_logs_policy]
}

# --- Security Control: Encrypted Flow Logs for "base" VPC ---
resource "aws_cloudwatch_log_group" "base_vpc_flow_logs" {
  name              = "/aws/vpc-flow-logs/base-vpc"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.flow_logs_key.arn # Encryption at rest for logs
  tags              = local.common_tags
}

resource "aws_flow_log" "base_vpc" {
  iam_role_arn         = aws_iam_role.flow_logs_role.arn
  log_destination_type = "cloud-watch-logs"
  log_group_name       = aws_cloudwatch_log_group.base_vpc_flow_logs.name
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.base.id

  tags = merge(local.common_tags, {
    Name = "base-vpc-flow-log"
  })

  depends_on = [aws_iam_role_policy.flow_logs_policy]
}
