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
  description = "AWS region for the infrastructure."
  type        = string
  default     = "us-east-1"
}

variable "common_tags" {
  description = "A map of tags to apply to all resources."
  type        = map(string)
  default = {
    ManagedBy = "Terraform"
    Project   = "VPC-Peering"
  }
}

################################################################################
# IAM Role and Policy for VPC Flow Logs
################################################################################

resource "aws_iam_role" "flow_logs_role" {
  name = "vpc-flow-logs-role"

  # Security Control: Least-privilege IAM role for VPC Flow Logs service.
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

  tags = var.common_tags
}

resource "aws_iam_policy" "flow_logs_policy" {
  name        = "vpc-flow-logs-policy"
  description = "Allows VPC Flow Logs to publish to CloudWatch Logs."

  # Security Control: Least-privilege IAM policy. No wildcards in actions.
  # Specifies exact permissions needed.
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
        Resource = "arn:aws:logs:*:*:log-group:*"
      },
    ]
  })
}

resource "aws_iam_role_policy_attachment" "flow_logs" {
  role       = aws_iam_role.flow_logs_role.name
  policy_arn = aws_iam_policy.flow_logs_policy.arn
}

################################################################################
# "Peer" VPC (Requester)
################################################################################

resource "aws_vpc" "peer" {
  cidr_block = "10.0.0.0/24"

  tags = merge(var.common_tags, {
    Name = "peer"
  })
}

resource "aws_cloudwatch_log_group" "peer_flow_logs" {
  name = "/aws/vpc-flow-logs/peer-vpc"
  # Security Control: Encryption at rest for logs using KMS.
  kms_key_id        = aws_kms_key.logs_key.arn
  retention_in_days = 90

  tags = var.common_tags
}

resource "aws_flow_log" "peer" {
  # Security Control: Enable VPC Flow Logs for traffic monitoring and security analysis.
  iam_role_arn    = aws_iam_role.flow_logs_role.arn
  log_destination = aws_cloudwatch_log_group.peer_flow_logs.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.peer.id

  tags = var.common_tags

  depends_on = [aws_iam_role_policy_attachment.flow_logs]
}

################################################################################
# "Base" VPC (Accepter)
################################################################################

resource "aws_vpc" "base" {
  cidr_block = "10.1.0.0/24"

  tags = merge(var.common_tags, {
    Name = "base"
  })
}

resource "aws_cloudwatch_log_group" "base_flow_logs" {
  name              = "/aws/vpc-flow-logs/base-vpc"
  kms_key_id        = aws_kms_key.logs_key.arn
  retention_in_days = 90

  tags = var.common_tags
}

resource "aws_flow_log" "base" {
  # Security Control: Enable VPC Flow Logs for traffic monitoring and security analysis.
  iam_role_arn    = aws_iam_role.flow_logs_role.arn
  log_destination = aws_cloudwatch_log_group.base_flow_logs.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.base.id

  tags = var.common_tags

  depends_on = [aws_iam_role_policy_attachment.flow_logs]
}

################################################################################
# KMS Key for Log Encryption
################################################################################

resource "aws_kms_key" "logs_key" {
  description             = "KMS key for encrypting CloudWatch logs"
  deletion_window_in_days = 7
  enable_key_rotation     = true

  tags = var.common_tags
}

################################################################################
# VPC Peering Connection and Routes
################################################################################

resource "aws_vpc_peering_connection" "pike" {
  vpc_id      = aws_vpc.peer.id
  peer_vpc_id = aws_vpc.base.id
  auto_accept = true # Assuming same account; for cross-account, this would be false.

  tags = merge(var.common_tags, {
    Name = "pike"
    pike = "permissions"
  })
}

resource "aws_route" "peer_to_base" {
  # Security Control: Creates a specific route for peered traffic. Avoids overly permissive routes.
  route_table_id            = aws_vpc.peer.main_route_table_id
  destination_cidr_block    = aws_vpc.base.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}

resource "aws_route" "base_to_peer" {
  # Security Control: Creates a specific route for peered traffic. Avoids overly permissive routes.
  route_table_id            = aws_vpc.base.main_route_table_id
  destination_cidr_block    = aws_vpc.peer.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}
