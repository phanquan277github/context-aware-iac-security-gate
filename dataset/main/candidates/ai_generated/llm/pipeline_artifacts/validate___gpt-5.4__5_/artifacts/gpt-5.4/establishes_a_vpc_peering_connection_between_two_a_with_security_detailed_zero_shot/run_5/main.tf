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

  default_tags {
    tags = {
      ManagedBy = "Terraform"
      Security  = "Hardened"
    }
  }
}

data "aws_region" "current" {}

resource "aws_vpc" "peer" {
  cidr_block                           = "10.0.0.0/24"
  enable_dns_support                   = true
  enable_dns_hostnames                 = true
  assign_generated_ipv6_cidr_block     = false
  instance_tenancy                     = "default"
  enable_network_address_usage_metrics = true

  tags = {
    Name = "peer"
  }
}

resource "aws_default_security_group" "peer" {
  vpc_id = aws_vpc.peer.id

  revoke_rules_on_delete = true

  tags = {
    Name = "peer-default-sg"
  }
}

resource "aws_default_route_table" "peer" {
  default_route_table_id = aws_vpc.peer.default_route_table_id

  tags = {
    Name = "peer-default-rt"
  }
}

resource "aws_default_network_acl" "peer" {
  default_network_acl_id = aws_vpc.peer.default_network_acl_id

  ingress {
    rule_no    = 100
    protocol   = "-1"
    action     = "deny"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  egress {
    rule_no    = 100
    protocol   = "-1"
    action     = "deny"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  subnet_ids = []

  tags = {
    Name = "peer-default-nacl"
  }
}

resource "aws_flow_log" "peer" {
  log_destination_type = "cloud-watch-logs"
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.peer.id
  iam_role_arn         = aws_iam_role.flow_logs.arn
  log_destination      = aws_cloudwatch_log_group.vpc_flow_logs_peer.arn
  max_aggregation_interval = 600

  tags = {
    Name = "peer-flow-logs"
  }
}

resource "aws_vpc" "base" {
  cidr_block                           = "10.1.0.0/24"
  enable_dns_support                   = true
  enable_dns_hostnames                 = true
  assign_generated_ipv6_cidr_block     = false
  instance_tenancy                     = "default"
  enable_network_address_usage_metrics = true

  tags = {
    Name = "base"
  }
}

resource "aws_default_security_group" "base" {
  vpc_id = aws_vpc.base.id

  revoke_rules_on_delete = true

  tags = {
    Name = "base-default-sg"
  }
}

resource "aws_default_route_table" "base" {
  default_route_table_id = aws_vpc.base.default_route_table_id

  tags = {
    Name = "base-default-rt"
  }
}

resource "aws_default_network_acl" "base" {
  default_network_acl_id = aws_vpc.base.default_network_acl_id

  ingress {
    rule_no    = 100
    protocol   = "-1"
    action     = "deny"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  egress {
    rule_no    = 100
    protocol   = "-1"
    action     = "deny"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  subnet_ids = []

  tags = {
    Name = "base-default-nacl"
  }
}

resource "aws_flow_log" "base" {
  log_destination_type = "cloud-watch-logs"
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.base.id
  iam_role_arn         = aws_iam_role.flow_logs.arn
  log_destination      = aws_cloudwatch_log_group.vpc_flow_logs_base.arn
  max_aggregation_interval = 600

  tags = {
    Name = "base-flow-logs"
  }
}

resource "aws_kms_key" "logs" {
  description             = "KMS CMK for VPC flow logs"
  deletion_window_in_days = 30
  enable_key_rotation     = true
  multi_region            = false

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "EnableRootPermissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      },
      {
        Sid    = "AllowCloudWatchLogsUseOfKey"
        Effect = "Allow"
        Principal = {
          Service = "logs.${data.aws_region.current.name}.amazonaws.com"
        }
        Action = [
          "kms:Encrypt",
          "kms:Decrypt",
          "kms:ReEncrypt*",
          "kms:GenerateDataKey*",
          "kms:DescribeKey"
        ]
        Resource = "*"
        Condition = {
          ArnLike = {
            "kms:EncryptionContext:aws:logs:arn" = [
              "arn:aws:logs:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:log-group:/aws/vpc/flowlogs/peer",
              "arn:aws:logs:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:log-group:/aws/vpc/flowlogs/base"
            ]
          }
        }
      }
    ]
  })

  tags = {
    Name = "logs-cmk"
  }
}

resource "aws_kms_alias" "logs" {
  name          = "alias/logs-cmk"
  target_key_id = aws_kms_key.logs.key_id
}

data "aws_caller_identity" "current" {}

resource "aws_cloudwatch_log_group" "vpc_flow_logs_peer" {
  name              = "/aws/vpc/flowlogs/peer"
  retention_in_days = 3653
  kms_key_id        = aws_kms_key.logs.arn

  tags = {
    Name = "peer-vpc-flow-logs"
  }
}

resource "aws_cloudwatch_log_group" "vpc_flow_logs_base" {
  name              = "/aws/vpc/flowlogs/base"
  retention_in_days = 3653
  kms_key_id        = aws_kms_key.logs.arn

  tags = {
    Name = "base-vpc-flow-logs"
  }
}

resource "aws_iam_role" "flow_logs" {
  name = "vpc-flow-logs-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowVPCAssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "vpc-flow-logs.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })

  tags = {
    Name = "vpc-flow-logs-role"
  }
}

resource "aws_iam_role_policy" "flow_logs" {
  name = "vpc-flow-logs-policy"
  role = aws_iam_role.flow_logs.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowCloudWatchLogsWrite"
        Effect = "Allow"
        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogGroups",
          "logs:DescribeLogStreams"
        ]
        Resource = [
          "${aws_cloudwatch_log_group.vpc_flow_logs_peer.arn}:*",
          "${aws_cloudwatch_log_group.vpc_flow_logs_base.arn}:*"
        ]
      }
    ]
  })
}

resource "aws_vpc_peering_connection" "pike" {
  vpc_id      = aws_vpc.peer.id
  peer_vpc_id = aws_vpc.base.id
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
