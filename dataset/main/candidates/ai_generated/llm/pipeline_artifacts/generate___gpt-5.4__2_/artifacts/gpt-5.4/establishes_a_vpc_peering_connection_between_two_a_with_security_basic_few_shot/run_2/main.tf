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
    tags = var.common_tags
  }
}

variable "aws_region" {
  description = "AWS region for all resources"
  type        = string
}

variable "peer_vpc_cidr" {
  description = "CIDR block for the peer VPC"
  type        = string
  default     = "10.0.0.0/24"
}

variable "base_vpc_cidr" {
  description = "CIDR block for the base VPC"
  type        = string
  default     = "10.1.0.0/24"
}

variable "common_tags" {
  description = "Common tags applied to all resources"
  type        = map(string)
  default = {
    ManagedBy = "Terraform"
  }
}

resource "aws_vpc" "peer" {
  cidr_block                           = var.peer_vpc_cidr
  enable_dns_support                   = true
  enable_dns_hostnames                 = true
  assign_generated_ipv6_cidr_block     = false
  instance_tenancy                     = "default"
  enable_network_address_usage_metrics = true

  tags = merge(var.common_tags, {
    Name = "peer"
  })
}

resource "aws_vpc" "base" {
  cidr_block                           = var.base_vpc_cidr
  enable_dns_support                   = true
  enable_dns_hostnames                 = true
  assign_generated_ipv6_cidr_block     = false
  instance_tenancy                     = "default"
  enable_network_address_usage_metrics = true

  tags = merge(var.common_tags, {
    Name = "base"
  })
}

resource "aws_flow_log" "peer" {
  log_destination_type = "cloud-watch-logs"
  log_group_name       = aws_cloudwatch_log_group.peer_flow_logs.name
  iam_role_arn         = aws_iam_role.vpc_flow_logs.arn
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.peer.id

  tags = merge(var.common_tags, {
    Name = "peer-flow-logs"
  })
}

resource "aws_flow_log" "base" {
  log_destination_type = "cloud-watch-logs"
  log_group_name       = aws_cloudwatch_log_group.base_flow_logs.name
  iam_role_arn         = aws_iam_role.vpc_flow_logs.arn
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.base.id

  tags = merge(var.common_tags, {
    Name = "base-flow-logs"
  })
}

resource "aws_cloudwatch_log_group" "peer_flow_logs" {
  name              = "/aws/vpc/flowlogs/peer"
  retention_in_days = 365

  tags = merge(var.common_tags, {
    Name = "peer-flow-logs"
  })
}

resource "aws_cloudwatch_log_group" "base_flow_logs" {
  name              = "/aws/vpc/flowlogs/base"
  retention_in_days = 365

  tags = merge(var.common_tags, {
    Name = "base-flow-logs"
  })
}

data "aws_iam_policy_document" "vpc_flow_logs_assume_role" {
  statement {
    sid     = "AllowVPCCFlowLogsServiceAssumeRole"
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["vpc-flow-logs.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "vpc_flow_logs" {
  name               = "vpc-flow-logs-role"
  assume_role_policy = data.aws_iam_policy_document.vpc_flow_logs_assume_role.json

  tags = merge(var.common_tags, {
    Name = "vpc-flow-logs-role"
  })
}

data "aws_iam_policy_document" "vpc_flow_logs_policy" {
  statement {
    sid    = "AllowCreateAndWriteFlowLogs"
    effect = "Allow"
    actions = [
      "logs:CreateLogDelivery",
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogGroups",
      "logs:DescribeLogStreams"
    ]
    resources = [
      aws_cloudwatch_log_group.peer_flow_logs.arn,
      "${aws_cloudwatch_log_group.peer_flow_logs.arn}:*",
      aws_cloudwatch_log_group.base_flow_logs.arn,
      "${aws_cloudwatch_log_group.base_flow_logs.arn}:*"
    ]
  }
}

resource "aws_iam_policy" "vpc_flow_logs" {
  name        = "vpc-flow-logs-policy"
  description = "Least-privilege policy for VPC Flow Logs to publish to CloudWatch Logs"
  policy      = data.aws_iam_policy_document.vpc_flow_logs_policy.json

  tags = merge(var.common_tags, {
    Name = "vpc-flow-logs-policy"
  })
}

resource "aws_iam_role_policy_attachment" "vpc_flow_logs" {
  role       = aws_iam_role.vpc_flow_logs.name
  policy_arn = aws_iam_policy.vpc_flow_logs.arn
}

resource "aws_vpc_peering_connection" "pike" {
  vpc_id      = aws_vpc.peer.id
  peer_vpc_id = aws_vpc.base.id
  auto_accept = true

  tags = merge(var.common_tags, {
    Name = "pike"
    pike = "permissions"
  })
}
