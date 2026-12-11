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
  description = "The AWS region to deploy the resources in."
  type        = string
  default     = "us-east-1"
}

variable "common_tags" {
  description = "A map of tags to assign to all resources."
  type        = map(string)
  default = {
    Terraform   = "true"
    Environment = "secure-peering-example"
  }
}

# --- KMS Key for Log Encryption ---

resource "aws_kms_key" "flow_logs_key" {
  description = "KMS key for encrypting VPC flow logs in CloudWatch"
  # Security Control: Enable key rotation for the KMS key.
  enable_key_rotation = true
  # Security Control: Set a deletion window to prevent accidental immediate deletion.
  deletion_window_in_days = 10

  tags = var.common_tags
}

# --- IAM for VPC Flow Logs ---

data "aws_iam_policy_document" "flow_logs_assume_role" {
  statement {
    effect  = "Allow"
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
  tags               = var.common_tags
}

data "aws_iam_policy_document" "flow_logs_policy" {
  statement {
    sid    = "AllowVPCFlowLogsToWriteToCloudWatch"
    effect = "Allow"
    # Access Control: Apply least-privilege principle, no wildcards in actions.
    actions = [
      "logs:CreateLogGroup",
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogGroups",
      "logs:DescribeLogStreams"
    ]
    # Access Control: Restrict to CloudWatch Logs resources.
    resources = ["arn:aws:logs:*:*:*"]
  }
}

resource "aws_iam_role_policy" "flow_logs_policy" {
  name   = "vpc-flow-logs-policy"
  role   = aws_iam_role.flow_logs_role.id
  policy = data.aws_iam_policy_document.flow_logs_policy.json
}

# --- VPC 1: "Peer" VPC and Associated Logging ---

resource "aws_vpc" "peer" {
  cidr_block           = "10.0.0.0/24"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(var.common_tags, {
    Name = "peer"
  })
}

resource "aws_cloudwatch_log_group" "peer_flow_logs" {
  name = "/aws/vpcflowlogs/peer-vpc"
  # Logging Control: Retain logs for compliance and forensic analysis.
  retention_in_days = 90
  # Encryption Control: Encrypt log data at rest using a customer-managed KMS key.
  kms_key_id = aws_kms_key.flow_logs_key.arn

  tags = var.common_tags
}

resource "aws_flow_log" "peer" {
  # Logging Control: Enable VPC Flow Logs for network traffic monitoring.
  iam_role_arn         = aws_iam_role.flow_logs_role.arn
  log_destination_type = "cloud-watch-logs"
  log_group_name       = aws_cloudwatch_log_group.peer_flow_logs.name
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.peer.id

  tags = merge(var.common_tags, {
    Name = "peer-vpc-flow-logs"
  })
}

# --- VPC 2: "Base" VPC and Associated Logging ---

resource "aws_vpc" "base" {
  cidr_block           = "10.1.0.0/24"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(var.common_tags, {
    Name = "base"
  })
}

resource "aws_cloudwatch_log_group" "base_flow_logs" {
  name = "/aws/vpcflowlogs/base-vpc"
  # Logging Control: Retain logs for compliance and forensic analysis.
  retention_in_days = 90
  # Encryption Control: Encrypt log data at rest using a customer-managed KMS key.
  kms_key_id = aws_kms_key.flow_logs_key.arn

  tags = var.common_tags
}

resource "aws_flow_log" "base" {
  # Logging Control: Enable VPC Flow Logs for network traffic monitoring.
  iam_role_arn         = aws_iam_role.flow_logs_role.arn
  log_destination_type = "cloud-watch-logs"
  log_group_name       = aws_cloudwatch_log_group.base_flow_logs.name
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.base.id

  tags = merge(var.common_tags, {
    Name = "base-vpc-flow-logs"
  })
}

# --- VPC Peering Connection and Routing ---

resource "aws_vpc_peering_connection" "pike" {
  # No Public Exposure: Peering connects two private networks.
  vpc_id      = aws_vpc.base.id
  peer_vpc_id = aws_vpc.peer.id
  auto_accept = true # Suitable when both VPCs are managed by the same account/Terraform state.

  tags = merge(var.common_tags, {
    Name = "pike"
    pike = "permissions"
  })
}

resource "aws_route" "base_to_peer" {
  # Access Control: Explicitly route traffic from base VPC to peer VPC CIDR.
  route_table_id            = aws_vpc.base.main_route_table_id
  destination_cidr_block    = aws_vpc.peer.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}

resource "aws_route" "peer_to_base" {
  # Access Control: Explicitly route traffic from peer VPC to base VPC CIDR.
  route_table_id            = aws_vpc.peer.main_route_table_id
  destination_cidr_block    = aws_vpc.base.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}
