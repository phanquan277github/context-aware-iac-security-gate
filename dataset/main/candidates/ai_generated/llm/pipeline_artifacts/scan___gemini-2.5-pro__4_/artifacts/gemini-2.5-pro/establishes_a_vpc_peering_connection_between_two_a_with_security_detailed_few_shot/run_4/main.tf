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

resource "aws_kms_key" "flow_logs_key" {
  description             = "KMS key for VPC Flow Logs"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  tags = {
    Name = "flow-logs-kms-key"
  }
}

resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc-flow-logs/secure-peering-logs"
  retention_in_days = 365
  kms_key_id        = aws_kms_key.flow_logs_key.arn
  tags = {
    Name = "vpc-flow-logs-group"
  }
}

resource "aws_iam_role" "flow_logs_role" {
  name = "vpc-flow-logs-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Sid    = "VPCFlowLogs"
        Principal = {
          Service = "vpc-flow-logs.amazonaws.com"
        }
      },
    ]
  })
  tags = {
    Name = "vpc-flow-logs-role"
  }
}

resource "aws_iam_policy" "flow_logs_policy" {
  name        = "vpc-flow-logs-policy"
  description = "Allows VPC Flow Logs to publish to CloudWatch Logs"
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogStreams"
        ]
        Effect   = "Allow"
        Resource = "${aws_cloudwatch_log_group.vpc_flow_logs.arn}:*"
      },
    ]
  })
}

resource "aws_iam_role_policy_attachment" "flow_logs_attachment" {
  role       = aws_iam_role.flow_logs_role.name
  policy_arn = aws_iam_policy.flow_logs_policy.arn
}

resource "aws_vpc" "peer" {
  cidr_block           = "10.0.0.0/24"
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name = "peer"
  }
}

resource "aws_vpc" "base" {
  cidr_block           = "10.1.0.0/24"
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name = "base"
  }
}

resource "aws_flow_log" "peer_vpc_flow_log" {
  log_destination_type = "cloud-watch-logs"
  log_destination      = aws_cloudwatch_log_group.vpc_flow_logs.arn
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.peer.id
  iam_role_arn         = aws_iam_role.flow_logs_role.arn
  tags = {
    Name = "peer-vpc-flow-log"
  }
}

resource "aws_flow_log" "base_vpc_flow_log" {
  log_destination_type = "cloud-watch-logs"
  log_destination      = aws_cloudwatch_log_group.vpc_flow_logs.arn
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.base.id
  iam_role_arn         = aws_iam_role.flow_logs_role.arn
  tags = {
    Name = "base-vpc-flow-log"
  }
}

resource "aws_default_security_group" "peer_default_sg" {
  vpc_id = aws_vpc.peer.id
  tags = {
    Name = "peer-default-sg"
  }
}

resource "aws_default_security_group" "base_default_sg" {
  vpc_id = aws_vpc.base.id
  tags = {
    Name = "base-default-sg"
  }
}

resource "aws_default_network_acl" "peer_default_nacl" {
  default_network_acl_id = aws_vpc.peer.default_network_acl_id

  # Deny all ingress by default
  ingress = [
    {
      protocol   = "-1"
      rule_no    = 100
      action     = "deny"
      cidr_block = "0.0.0.0/0"
      from_port  = 0
      to_port    = 0
    }
  ]
  # Deny all egress by default
  egress = [
    {
      protocol   = "-1"
      rule_no    = 100
      action     = "deny"
      cidr_block = "0.0.0.0/0"
      from_port  = 0
      to_port    = 0
    }
  ]
  tags = {
    Name = "peer-default-nacl"
  }
}

resource "aws_default_network_acl" "base_default_nacl" {
  default_network_acl_id = aws_vpc.base.default_network_acl_id

  # Deny all ingress by default
  ingress = [
    {
      protocol   = "-1"
      rule_no    = 100
      action     = "deny"
      cidr_block = "0.0.0.0/0"
      from_port  = 0
      to_port    = 0
    }
  ]
  # Deny all egress by default
  egress = [
    {
      protocol   = "-1"
      rule_no    = 100
      action     = "deny"
      cidr_block = "0.0.0.0/0"
      from_port  = 0
      to_port    = 0
    }
  ]
  tags = {
    Name = "base-default-nacl"
  }
}

resource "aws_vpc_peering_connection" "pike" {
  vpc_id        = aws_vpc.base.id
  peer_vpc_id   = aws_vpc.peer.id
  peer_owner_id = data.aws_caller_identity.current.account_id
  peer_region   = data.aws_region.current.name
  auto_accept   = true

  tags = {
    Name = "pike"
    pike = "permissions"
  }
}

resource "aws_vpc_peering_connection_options" "pike_options" {
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id

  accepter {
    allow_remote_vpc_dns_resolution = true
  }

  requester {
    allow_remote_vpc_dns_resolution = true
  }
}

resource "aws_route" "peer_to_base" {
  route_table_id            = aws_vpc.peer.main_route_table_id
  destination_cidr_block    = aws_vpc.base.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}

resource "aws_route" "base_to_peer" {
  route_table_id            = aws_vpc.base.main_route_table_id
  destination_cidr_block    = aws_vpc.peer.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}
