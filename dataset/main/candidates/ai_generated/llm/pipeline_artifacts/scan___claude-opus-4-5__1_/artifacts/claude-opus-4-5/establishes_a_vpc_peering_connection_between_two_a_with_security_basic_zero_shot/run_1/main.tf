terraform {
  required_version = ">= 1.0.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

# Get current AWS account ID for resource policies
data "aws_caller_identity" "current" {}

# VPC "peer" with CIDR block 10.0.0.0/24
resource "aws_vpc" "peer" {
  cidr_block           = "10.0.0.0/24"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "peer"
    pike = "permissions"
  }
}

# VPC "base" with CIDR block 10.1.0.0/24
resource "aws_vpc" "base" {
  cidr_block           = "10.0.0.0/24"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "base"
    pike = "permissions"
  }
}

# VPC Flow Logs for peer VPC - Security best practice for monitoring
resource "aws_flow_log" "peer" {
  vpc_id               = aws_vpc.peer.id
  traffic_type         = "ALL"
  log_destination_type = "cloud-watch-logs"
  log_destination      = aws_cloudwatch_log_group.vpc_flow_logs_peer.arn
  iam_role_arn         = aws_iam_role.vpc_flow_logs.arn

  tags = {
    Name = "peer-vpc-flow-logs"
    pike = "permissions"
  }
}

# VPC Flow Logs for base VPC - Security best practice for monitoring
resource "aws_flow_log" "base" {
  vpc_id               = aws_vpc.base.id
  traffic_type         = "ALL"
  log_destination_type = "cloud-watch-logs"
  log_destination      = aws_cloudwatch_log_group.vpc_flow_logs_base.arn
  iam_role_arn         = aws_iam_role.vpc_flow_logs.arn

  tags = {
    Name = "base-vpc-flow-logs"
    pike = "permissions"
  }
}

# CloudWatch Log Group for peer VPC Flow Logs with encryption
resource "aws_cloudwatch_log_group" "vpc_flow_logs_peer" {
  name              = "/aws/vpc/flow-logs/peer"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.vpc_flow_logs.arn

  tags = {
    Name = "peer-vpc-flow-logs"
    pike = "permissions"
  }
}

# CloudWatch Log Group for base VPC Flow Logs with encryption
resource "aws_cloudwatch_log_group" "vpc_flow_logs_base" {
  name              = "/aws/vpc/flow-logs/base"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.vpc_flow_logs.arn

  tags = {
    Name = "base-vpc-flow-logs"
    pike = "permissions"
  }
}

# KMS key for encrypting VPC Flow Logs
resource "aws_kms_key" "vpc_flow_logs" {
  description             = "KMS key for VPC Flow Logs encryption"
  deletion_window_in_days = 30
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
        Sid    = "Allow CloudWatch Logs"
        Effect = "Allow"
        Principal = {
          Service = "logs.amazonaws.com"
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
            "kms:EncryptionContext:aws:logs:arn" = "arn:aws:logs:*:${data.aws_caller_identity.current.account_id}:log-group:/aws/vpc/flow-logs/*"
          }
        }
      }
    ]
  })

  tags = {
    Name = "vpc-flow-logs-kms-key"
    pike = "permissions"
  }
}

resource "aws_kms_alias" "vpc_flow_logs" {
  name          = "alias/vpc-flow-logs"
  target_key_id = aws_kms_key.vpc_flow_logs.key_id
}

# IAM Role for VPC Flow Logs
resource "aws_iam_role" "vpc_flow_logs" {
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

# IAM Policy for VPC Flow Logs - Least privilege
resource "aws_iam_role_policy" "vpc_flow_logs" {
  name = "vpc-flow-logs-policy"
  role = aws_iam_role.vpc_flow_logs.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogGroups",
          "logs:DescribeLogStreams"
        ]
        Effect   = "Allow"
        Resource = "*"
      }
    ]
  })
}

# VPC Peering Connection named "pike" between peer and base VPCs
resource "aws_vpc_peering_connection" "pike" {
  vpc_id      = aws_vpc.peer.id
  peer_vpc_id = aws_vpc.base.id
  auto_accept = true

  # Enable DNS resolution for private hostnames across peered VPCs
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

# Default security group for peer VPC - Restricts all traffic by default
resource "aws_default_security_group" "peer" {
  vpc_id = aws_vpc.peer.id

  # No ingress rules - deny all inbound by default
  # No egress rules - deny all outbound by default
  # This ensures no traffic flows unless explicitly allowed by other security groups

  tags = {
    Name = "peer-default-sg-restricted"
    pike = "permissions"
  }
}

# Default security group for base VPC - Restricts all traffic by default
resource "aws_default_security_group" "base" {
  vpc_id = aws_vpc.base.id

  # No ingress rules - deny all inbound by default
  # No egress rules - deny all outbound by default
  # This ensures no traffic flows unless explicitly allowed by other security groups

  tags = {
    Name = "base-default-sg-restricted"
    pike = "permissions"
  }
}

# Route table for peer VPC to route traffic to base VPC via peering
resource "aws_route_table" "peer" {
  vpc_id = aws_vpc.peer.id

  route {
    cidr_block                = aws_vpc.base.cidr_block
    vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
  }

  tags = {
    Name = "peer-route-table"
    pike = "permissions"
  }
}

# Route table for base VPC to route traffic to peer VPC via peering
resource "aws_route_table" "base" {
  vpc_id = aws_vpc.base.id

  route {
    cidr_block                = aws_vpc.peer.cidr_block
    vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
  }

  tags = {
    Name = "base-route-table"
    pike = "permissions"
  }
}

# Network ACL for peer VPC with restrictive rules
resource "aws_network_acl" "peer" {
  vpc_id = aws_vpc.peer.id

  # Allow inbound from base VPC CIDR only
  ingress {
    protocol   = -1
    rule_no    = 100
    action     = "allow"
    cidr_block = aws_vpc.base.cidr_block
    from_port  = 0
    to_port    = 0
  }

  # Allow outbound to base VPC CIDR only
  egress {
    protocol   = -1
    rule_no    = 100
    action     = "allow"
    cidr_block = aws_vpc.base.cidr_block
    from_port  = 0
    to_port    = 0
  }

  tags = {
    Name = "peer-nacl"
    pike = "permissions"
  }
}

# Network ACL for base VPC with restrictive rules
resource "aws_network_acl" "base" {
  vpc_id = aws_vpc.base.id

  # Allow inbound from peer VPC CIDR only
  ingress {
    protocol   = -1
    rule_no    = 100
    action     = "allow"
    cidr_block = aws_vpc.peer.cidr_block
    from_port  = 0
    to_port    = 0
  }

  # Allow outbound to peer VPC CIDR only
  egress {
    protocol   = -1
    rule_no    = 100
    action     = "allow"
    cidr_block = aws_vpc.peer.cidr_block
    from_port  = 0
    to_port    = 0
  }

  tags = {
    Name = "base-nacl"
    pike = "permissions"
  }
}
