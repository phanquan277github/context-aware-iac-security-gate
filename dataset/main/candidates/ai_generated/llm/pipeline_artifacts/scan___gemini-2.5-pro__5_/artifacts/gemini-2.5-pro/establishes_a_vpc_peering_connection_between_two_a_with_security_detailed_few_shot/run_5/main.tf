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

# KMS Key for encrypting CloudWatch Logs for VPC Flow Logs
resource "aws_kms_key" "flow_logs_key" {
  description             = "KMS key for encrypting VPC Flow Logs"
  deletion_window_in_days = 10
  enable_key_rotation     = true
  policy = jsonencode({
    Version = "2012-10-17"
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
            "kms:EncryptionContext:aws:logs:log-group-arn" = "arn:aws:logs:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:log-group:*"
          }
        }
      }
    ]
  })

  tags = {
    Name        = "vpc-flow-logs-key"
    pike        = "permissions"
    Description = "Used for VPC Flow Log encryption"
  }
}

# IAM Role and Policy for VPC Flow Logs
resource "aws_iam_role" "flow_logs_role" {
  name = "vpc-flow-logs-role"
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
    Name = "vpc-flow-logs-role"
    pike = "permissions"
  }
}

data "aws_iam_policy_document" "flow_logs_policy_doc" {
  statement {
    sid    = "AllowFlowLogsToWriteToCloudWatch"
    effect = "Allow"
    actions = [
      "logs:CreateLogGroup",
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogGroups",
      "logs:DescribeLogStreams"
    ]
    resources = [
      aws_cloudwatch_log_group.base_vpc_flow_logs.arn,
      aws_cloudwatch_log_group.peer_vpc_flow_logs.arn
    ]
  }
}

resource "aws_iam_role_policy" "flow_logs_policy" {
  name   = "vpc-flow-logs-policy"
  role   = aws_iam_role.flow_logs_role.id
  policy = data.aws_iam_policy_document.flow_logs_policy_doc.json
}

# CloudWatch Log Groups for VPC Flow Logs
resource "aws_cloudwatch_log_group" "base_vpc_flow_logs" {
  name              = "/aws/vpc/base-flow-logs"
  retention_in_days = 30
  kms_key_id        = aws_kms_key.flow_logs_key.arn

  tags = {
    Name = "base-vpc-flow-logs"
    pike = "permissions"
  }
}

resource "aws_cloudwatch_log_group" "peer_vpc_flow_logs" {
  name              = "/aws/vpc/peer-flow-logs"
  retention_in_days = 30
  kms_key_id        = aws_kms_key.flow_logs_key.arn

  tags = {
    Name = "peer-vpc-flow-logs"
    pike = "permissions"
  }
}

# VPC "peer" configuration
resource "aws_vpc" "peer" {
  cidr_block           = "10.0.0.0/24"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "peer"
    pike = "permissions"
  }
}

# VPC "base" configuration
resource "aws_vpc" "base" {
  cidr_block           = "10.1.0.0/24"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "base"
    pike = "permissions"
  }
}

# Secure default resources for "peer" VPC
resource "aws_default_security_group" "peer_default_sg" {
  vpc_id = aws_vpc.peer.id

  tags = {
    Name = "peer-default-sg"
    pike = "permissions"
  }
}

resource "aws_default_network_acl" "peer_default_nacl" {
  default_network_acl_id = aws_vpc.peer.default_network_acl_id

  egress = []
  ingress = []

  tags = {
    Name = "peer-default-nacl"
    pike = "permissions"
  }
}

# Secure default resources for "base" VPC
resource "aws_default_security_group" "base_default_sg" {
  vpc_id = aws_vpc.base.id

  tags = {
    Name = "base-default-sg"
    pike = "permissions"
  }
}

resource "aws_default_network_acl" "base_default_nacl" {
  default_network_acl_id = aws_vpc.base.default_network_acl_id

  egress = []
  ingress = []

  tags = {
    Name = "base-default-nacl"
    pike = "permissions"
  }
}

# VPC Flow Log Configurations
resource "aws_flow_log" "peer_vpc_flow_log" {
  log_destination_type = "cloud-watch-logs"
  log_group_name       = aws_cloudwatch_log_group.peer_vpc_flow_logs.name
  iam_role_arn         = aws_iam_role.flow_logs_role.arn
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.peer.id

  tags = {
    Name = "peer-vpc-flow-log"
    pike = "permissions"
  }
}

resource "aws_flow_log" "base_vpc_flow_log" {
  log_destination_type = "cloud-watch-logs"
  log_group_name       = aws_cloudwatch_log_group.base_vpc_flow_logs.name
  iam_role_arn         = aws_iam_role.flow_logs_role.arn
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.base.id

  tags = {
    Name = "base-vpc-flow-log"
    pike = "permissions"
  }
}

# VPC Peering Connection
resource "aws_vpc_peering_connection" "pike" {
  peer_vpc_id = aws_vpc.peer.id
  vpc_id      = aws_vpc.base.id
  auto_accept = true

  accepter {
    allow_remote_vpc_dns_resolution = true
  }

  requester {
    allow_remote_vpc_dns_resolution = true
  }

  tags = {
    Name = "pike"
    pike = "permissions"
  }
}

# Routing for Peering Connection
resource "aws_route" "base_to_peer" {
  route_table_id            = aws_vpc.base.main_route_table_id
  destination_cidr_block    = aws_vpc.peer.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}

resource "aws_route" "peer_to_base" {
  route_table_id            = aws_vpc.peer.main_route_table_id
  destination_cidr_block    = aws_vpc.base.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}
