terraform {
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

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# Secure KMS Key for encrypting logs
resource "aws_kms_key" "vpc_flow_logs_key" {
  description             = "KMS key for encrypting VPC Flow Logs"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  tags = {
    Name        = "vpc-flow-logs-key"
    Environment = "secure-peering"
  }
}

data "aws_iam_policy_document" "vpc_flow_logs_key_policy" {
  statement {
    sid    = "Allow administration of the key"
    effect = "Allow"
    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"]
    }
    actions   = ["kms:*"]
    resources = ["*"]
  }

  statement {
    sid    = "Allow VPC Flow Logs to use the key"
    effect = "Allow"
    principals {
      type        = "Service"
      identifiers = ["logs.${data.aws_region.current.name}.amazonaws.com"]
    }
    actions = [
      "kms:Encrypt*",
      "kms:Decrypt*",
      "kms:ReEncrypt*",
      "kms:GenerateDataKey*",
      "kms:Describe*"
    ]
    resources = ["*"]
    condition {
      test     = "ArnLike"
      variable = "kms:EncryptionContext:aws:logs:arn"
      values   = ["arn:aws:logs:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:log-group:*"]
    }
  }
}

resource "aws_kms_key_policy" "vpc_flow_logs_key_policy" {
  key_id = aws_kms_key.vpc_flow_logs_key.id
  policy = data.aws_iam_policy_document.vpc_flow_logs_key_policy.json
}

# Secure CloudWatch Log Group for VPC Flow Logs
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc-flow-logs/secure-peering"
  retention_in_days = 365
  kms_key_id        = aws_kms_key.vpc_flow_logs_key.arn
  tags = {
    Name        = "vpc-flow-logs-secure-peering"
    Environment = "secure-peering"
  }
}

# IAM Role for VPC Flow Logs
resource "aws_iam_role" "vpc_flow_logs_role" {
  name = "vpc-flow-logs-role-secure-peering"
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
  tags = {
    Name        = "vpc-flow-logs-role-secure-peering"
    Environment = "secure-peering"
  }
}

resource "aws_iam_role_policy" "vpc_flow_logs_policy" {
  name = "vpc-flow-logs-policy-secure-peering"
  role = aws_iam_role.vpc_flow_logs_role.id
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
        Resource = aws_cloudwatch_log_group.vpc_flow_logs.arn
      }
    ]
  })
}

# VPC "base" configuration
resource "aws_vpc" "base" {
  cidr_block           = "10.1.0.0/24"
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags = {
    Name        = "base"
    Environment = "secure-peering"
  }
}

resource "aws_flow_log" "base_vpc_flow_log" {
  iam_role_arn    = aws_iam_role.vpc_flow_logs_role.arn
  log_destination = aws_cloudwatch_log_group.vpc_flow_logs.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.base.id
  tags = {
    Name        = "base-vpc-flow-log"
    Environment = "secure-peering"
  }
}

resource "aws_route_table" "base" {
  vpc_id = aws_vpc.base.id
  tags = {
    Name        = "base-route-table"
    Environment = "secure-peering"
  }
}

# VPC "peer" configuration
resource "aws_vpc" "peer" {
  cidr_block           = "10.0.0.0/24"
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags = {
    Name        = "peer"
    Environment = "secure-peering"
  }
}

resource "aws_flow_log" "peer_vpc_flow_log" {
  iam_role_arn    = aws_iam_role.vpc_flow_logs_role.arn
  log_destination = aws_cloudwatch_log_group.vpc_flow_logs.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.peer.id
  tags = {
    Name        = "peer-vpc-flow-log"
    Environment = "secure-peering"
  }
}

resource "aws_route_table" "peer" {
  vpc_id = aws_vpc.peer.id
  tags = {
    Name        = "peer-route-table"
    Environment = "secure-peering"
  }
}

# VPC Peering Connection
resource "aws_vpc_peering_connection" "pike" {
  peer_vpc_id = aws_vpc.peer.id
  vpc_id      = aws_vpc.base.id
  auto_accept = false # Set to false for security; accepter resource will handle it.
  tags = {
    Name = "pike"
    pike = "permissions"
  }
}

resource "aws_vpc_peering_connection_accepter" "pike" {
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
  auto_accept               = true
  tags = {
    Name        = "pike-peering-accepter"
    Environment = "secure-peering"
  }
}

# Routes to enable traffic flow across the peering connection
resource "aws_route" "base_to_peer" {
  route_table_id            = aws_route_table.base.id
  destination_cidr_block    = aws_vpc.peer.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}

resource "aws_route" "peer_to_base" {
  route_table_id            = aws_route_table.peer.id
  destination_cidr_block    = aws_vpc.base.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}
