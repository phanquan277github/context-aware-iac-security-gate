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
  region = var.aws_region

  default_tags {
    tags = {
      Project     = "vpc-peering"
      Environment = "secure"
      ManagedBy   = "terraform"
    }
  }
}

variable "aws_region" {
  description = "AWS region for all resources."
  type        = string
  default     = "us-east-1"
}

locals {
  common_tags = {
    Project     = "vpc-peering"
    Environment = "secure"
    ManagedBy   = "terraform"
  }
}

# VPC Flow Logs log group encrypted with a customer-managed KMS key.
resource "aws_kms_key" "flow_logs" {
  description             = "KMS key for VPC Flow Logs CloudWatch log group encryption"
  deletion_window_in_days = 30
  enable_key_rotation     = true

  tags = merge(local.common_tags, {
    Name = "flow-logs-kms-key"
  })
}

resource "aws_kms_alias" "flow_logs" {
  name          = "alias/vpc-flow-logs"
  target_key_id = aws_kms_key.flow_logs.key_id
}

data "aws_iam_policy_document" "flow_logs_assume_role" {
  statement {
    sid     = "AllowVPCAssumeRole"
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["vpc-flow-logs.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "flow_logs" {
  name               = "vpc-flow-logs-role"
  assume_role_policy = data.aws_iam_policy_document.flow_logs_assume_role.json

  tags = merge(local.common_tags, {
    Name = "vpc-flow-logs-role"
  })
}

data "aws_iam_policy_document" "flow_logs_policy" {
  statement {
    sid    = "AllowCloudWatchLogsWrite"
    effect = "Allow"
    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogStreams"
    ]
    resources = [
      "${aws_cloudwatch_log_group.vpc_flow_logs.arn}:*"
    ]
  }
}

resource "aws_iam_role_policy" "flow_logs" {
  name   = "vpc-flow-logs-policy"
  role   = aws_iam_role.flow_logs.id
  policy = data.aws_iam_policy_document.flow_logs_policy.json
}

resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc/flow-logs"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.flow_logs.arn

  tags = merge(local.common_tags, {
    Name = "vpc-flow-logs"
  })
}

resource "aws_vpc" "peer" {
  cidr_block           = "10.0.0.0/24"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(local.common_tags, {
    Name = "peer"
  })
}

resource "aws_vpc" "base" {
  cidr_block           = "10.1.0.0/24"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(local.common_tags, {
    Name = "base"
  })
}

# Private subnets only; no public exposure.
resource "aws_subnet" "peer_private" {
  vpc_id                  = aws_vpc.peer.id
  cidr_block              = "10.0.0.0/25"
  map_public_ip_on_launch = false

  tags = merge(local.common_tags, {
    Name = "peer-private"
  })
}

resource "aws_subnet" "base_private" {
  vpc_id                  = aws_vpc.base.id
  cidr_block              = "10.1.0.0/25"
  map_public_ip_on_launch = false

  tags = merge(local.common_tags, {
    Name = "base-private"
  })
}

resource "aws_route_table" "peer_private" {
  vpc_id = aws_vpc.peer.id

  tags = merge(local.common_tags, {
    Name = "peer-private-rt"
  })
}

resource "aws_route_table" "base_private" {
  vpc_id = aws_vpc.base.id

  tags = merge(local.common_tags, {
    Name = "base-private-rt"
  })
}

resource "aws_route_table_association" "peer_private" {
  subnet_id      = aws_subnet.peer_private.id
  route_table_id = aws_route_table.peer_private.id
}

resource "aws_route_table_association" "base_private" {
  subnet_id      = aws_subnet.base_private.id
  route_table_id = aws_route_table.base_private.id
}

resource "aws_vpc_peering_connection" "pike" {
  vpc_id      = aws_vpc.peer.id
  peer_vpc_id = aws_vpc.base.id
  auto_accept = true

  requester {
    allow_remote_vpc_dns_resolution = true
  }

  accepter {
    allow_remote_vpc_dns_resolution = true
  }

  tags = merge(local.common_tags, {
    Name = "pike"
    pike = "permissions"
  })
}

resource "aws_route" "peer_to_base" {
  route_table_id            = aws_route_table.peer_private.id
  destination_cidr_block    = aws_vpc.base.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}

resource "aws_route" "base_to_peer" {
  route_table_id            = aws_route_table.base_private.id
  destination_cidr_block    = aws_vpc.peer.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}

resource "aws_flow_log" "peer" {
  iam_role_arn         = aws_iam_role.flow_logs.arn
  log_destination_type = "cloud-watch-logs"
  log_destination      = aws_cloudwatch_log_group.vpc_flow_logs.arn
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.peer.id

  tags = merge(local.common_tags, {
    Name = "peer-flow-log"
  })
}

resource "aws_flow_log" "base" {
  iam_role_arn         = aws_iam_role.flow_logs.arn
  log_destination_type = "cloud-watch-logs"
  log_destination      = aws_cloudwatch_log_group.vpc_flow_logs.arn
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.base.id

  tags = merge(local.common_tags, {
    Name = "base-flow-log"
  })
}
