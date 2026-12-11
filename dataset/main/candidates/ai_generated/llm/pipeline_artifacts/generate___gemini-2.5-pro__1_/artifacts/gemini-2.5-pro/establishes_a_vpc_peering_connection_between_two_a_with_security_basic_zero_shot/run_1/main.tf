terraform {
  required_version = ">= 1.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  # Configure your AWS region
  region = "us-east-1"
}

# --- Standard Tags for all resources ---
locals {
  standard_tags = {
    ManagedBy   = "Terraform"
    Project     = "VPC-Peering-Example"
    Environment = "Development"
  }
}

# --- Requester VPC ("peer") ---
resource "aws_vpc" "peer" {
  cidr_block           = "10.0.0.0/24"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(local.standard_tags, {
    Name = "peer-vpc"
  })
}

# --- Accepter VPC ("base") ---
resource "aws_vpc" "base" {
  cidr_block           = "10.1.0.0/24"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(local.standard_tags, {
    Name = "base-vpc"
  })
}

# --- VPC Peering Connection ---
resource "aws_vpc_peering_connection" "pike" {
  vpc_id        = aws_vpc.base.id
  peer_vpc_id   = aws_vpc.peer.id
  auto_accept   = true # Automatically accept the peering request (for same-account peering)
  peer_owner_id = data.aws_caller_identity.current.account_id
  peer_region   = data.aws_region.current.name

  tags = merge(local.standard_tags, {
    Name = "pike"
    pike = "permissions"
  })
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# --- Route Table for the "peer" VPC ---
resource "aws_route" "peer_to_base" {
  # Security: Route only to the specific peered VPC CIDR, avoiding overly broad routes.
  route_table_id            = aws_vpc.peer.main_route_table_id
  destination_cidr_block    = aws_vpc.base.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}

# --- Route Table for the "base" VPC ---
resource "aws_route" "base_to_peer" {
  # Security: Route only to the specific peered VPC CIDR, avoiding overly broad routes.
  route_table_id            = aws_vpc.base.main_route_table_id
  destination_cidr_block    = aws_vpc.peer.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}

# --- IAM Role and Policy for VPC Flow Logs ---
# Security: Create a dedicated IAM Role with a least-privilege policy for VPC Flow Logs to write to CloudWatch.
data "aws_iam_policy_document" "vpc_flow_log_assume_role" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["vpc-flow-logs.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "vpc_flow_log_role" {
  name               = "vpc-flow-log-role"
  assume_role_policy = data.aws_iam_policy_document.vpc_flow_log_assume_role.json
  tags               = local.standard_tags
}

data "aws_iam_policy_document" "vpc_flow_log_policy" {
  statement {
    actions = [
      "logs:CreateLogGroup",
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogGroups",
      "logs:DescribeLogStreams"
    ]
    resources = ["arn:aws:logs:*:*:*"] # Limited to log actions
  }
}

resource "aws_iam_role_policy" "vpc_flow_log_policy" {
  name   = "vpc-flow-log-policy"
  role   = aws_iam_role.vpc_flow_log_role.id
  policy = data.aws_iam_policy_document.vpc_flow_log_policy.json
}


# --- Logging and Monitoring: VPC Flow Logs for "peer" VPC ---
# Security: Enable VPC Flow Logs for traffic monitoring, security analysis, and troubleshooting.
resource "aws_cloudwatch_log_group" "peer_vpc_flow_logs" {
  name              = "/aws/vpcflowlogs/peer-vpc"
  retention_in_days = 90 # Security: Set a retention policy for logs.
  tags              = local.standard_tags
}

resource "aws_flow_log" "peer_vpc_flow_log" {
  iam_role_arn    = aws_iam_role.vpc_flow_log_role.arn
  log_destination = aws_cloudwatch_log_group.peer_vpc_flow_logs.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.peer.id

  tags = merge(local.standard_tags, {
    Name = "peer-vpc-flow-log"
  })

  depends_on = [aws_iam_role_policy.vpc_flow_log_policy]
}


# --- Logging and Monitoring: VPC Flow Logs for "base" VPC ---
# Security: Enable VPC Flow Logs for traffic monitoring, security analysis, and troubleshooting.
resource "aws_cloudwatch_log_group" "base_vpc_flow_logs" {
  name              = "/aws/vpcflowlogs/base-vpc"
  retention_in_days = 90 # Security: Set a retention policy for logs.
  tags              = local.standard_tags
}

resource "aws_flow_log" "base_vpc_flow_log" {
  iam_role_arn    = aws_iam_role.vpc_flow_log_role.arn
  log_destination = aws_cloudwatch_log_group.base_vpc_flow_logs.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.base.id

  tags = merge(local.standard_tags, {
    Name = "base-vpc-flow-log"
  })

  depends_on = [aws_iam_role_policy.vpc_flow_log_policy]
}
