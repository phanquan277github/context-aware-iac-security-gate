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

# Data source to get current AWS account ID for resource ownership
data "aws_caller_identity" "current" {}

# First VPC - "peer" with CIDR 10.0.0.0/24
resource "aws_vpc" "peer" {
  cidr_block           = "10.0.0.0/24"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "peer"
    pike = "permissions"
  }
}

# Second VPC - "base" with CIDR 10.1.0.0/24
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
  iam_role_arn    = aws_iam_role.vpc_flow_log_role.arn
  log_destination = aws_cloudwatch_log_group.peer_flow_logs.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.peer.id

  tags = {
    Name = "peer-vpc-flow-logs"
    pike = "permissions"
  }
}

# VPC Flow Logs for base VPC - Security best practice for monitoring
resource "aws_flow_log" "base" {
  iam_role_arn    = aws_iam_role.vpc_flow_log_role.arn
  log_destination = aws_cloudwatch_log_group.base_flow_logs.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.base.id

  tags = {
    Name = "base-vpc-flow-logs"
    pike = "permissions"
  }
}

# CloudWatch Log Group for peer VPC flow logs with encryption
resource "aws_cloudwatch_log_group" "peer_flow_logs" {
  name              = "/aws/vpc/peer-flow-logs"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.flow_logs.arn

  tags = {
    Name = "peer-vpc-flow-logs"
    pike = "permissions"
  }
}

# CloudWatch Log Group for base VPC flow logs with encryption
resource "aws_cloudwatch_log_group" "base_flow_logs" {
  name              = "/aws/vpc/base-flow-logs"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.flow_logs.arn

  tags = {
    Name = "base-vpc-flow-logs"
    pike = "permissions"
  }
}

# KMS key for encrypting flow logs - Security best practice
resource "aws_kms_key" "flow_logs" {
  description             = "KMS key for VPC flow logs encryption"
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
            "kms:EncryptionContext:aws:logs:arn" = "arn:aws:logs:*:${data.aws_caller_identity.current.account_id}:*"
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

resource "aws_kms_alias" "flow_logs" {
  name          = "alias/vpc-flow-logs-key"
  target_key_id = aws_kms_key.flow_logs.key_id
}

# IAM role for VPC Flow Logs with least-privilege policy
resource "aws_iam_role" "vpc_flow_log_role" {
  name = "vpc-flow-log-role"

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
    Name = "vpc-flow-log-role"
    pike = "permissions"
  }
}

# IAM policy for VPC Flow Logs - Least privilege principle
resource "aws_iam_role_policy" "vpc_flow_log_policy" {
  name = "vpc-flow-log-policy"
  role = aws_iam_role.vpc_flow_log_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogGroups",
          "logs:DescribeLogStreams"
        ]
        Resource = [
          aws_cloudwatch_log_group.peer_flow_logs.arn,
          "${aws_cloudwatch_log_group.peer_flow_logs.arn}:*",
          aws_cloudwatch_log_group.base_flow_logs.arn,
          "${aws_cloudwatch_log_group.base_flow_logs.arn}:*"
        ]
      }
    ]
  })
}

# VPC Peering Connection - "pike" connecting peer and base VPCs
resource "aws_vpc_peering_connection" "pike" {
  peer_vpc_id = aws_vpc.peer.id
  vpc_id      = aws_vpc.base.id
  auto_accept = true # Auto-accept since both VPCs are in the same account

  # Enable DNS resolution across the peering connection for private DNS
  requester {
    allow_remote_vpc_dns_resolution = true
  }

  accepter {
    allow_remote_vpc_dns_resolution = true
  }

  tags = {
    Name = "pike"
    pike = "permissions"
  }
}

# Route table for peer VPC to route traffic to base VPC through peering connection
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

# Route table for base VPC to route traffic to peer VPC through peering connection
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

# Private subnet in peer VPC - No public exposure
resource "aws_subnet" "peer_private" {
  vpc_id                  = aws_vpc.peer.id
  cidr_block              = "10.0.0.0/26"
  map_public_ip_on_launch = false # Security: No public IPs by default

  tags = {
    Name = "peer-private-subnet"
    pike = "permissions"
  }
}

# Private subnet in base VPC - No public exposure
resource "aws_subnet" "base_private" {
  vpc_id                  = aws_vpc.base.id
  cidr_block              = "10.1.0.0/26"
  map_public_ip_on_launch = false # Security: No public IPs by default

  tags = {
    Name = "base-private-subnet"
    pike = "permissions"
  }
}

# Associate route table with peer private subnet
resource "aws_route_table_association" "peer_private" {
  subnet_id      = aws_subnet.peer_private.id
  route_table_id = aws_route_table.peer.id
}

# Associate route table with base private subnet
resource "aws_route_table_association" "base_private" {
  subnet_id      = aws_subnet.base_private.id
  route_table_id = aws_route_table.base.id
}

# Network ACL for peer VPC with restrictive rules
resource "aws_network_acl" "peer" {
  vpc_id     = aws_vpc.peer.id
  subnet_ids = [aws_subnet.peer_private.id]

  # Allow inbound traffic from base VPC only
  ingress {
    protocol   = -1
    rule_no    = 100
    action     = "allow"
    cidr_block = aws_vpc.base.cidr_block
    from_port  = 0
    to_port    = 0
  }

  # Allow outbound traffic to base VPC only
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
  vpc_id     = aws_vpc.base.id
  subnet_ids = [aws_subnet.base_private.id]

  # Allow inbound traffic from peer VPC only
  ingress {
    protocol   = -1
    rule_no    = 100
    action     = "allow"
    cidr_block = aws_vpc.peer.cidr_block
    from_port  = 0
    to_port    = 0
  }

  # Allow outbound traffic to peer VPC only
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

# Default security group for peer VPC - Restrictive by default
resource "aws_default_security_group" "peer" {
  vpc_id = aws_vpc.peer.id

  # Allow traffic from base VPC only
  ingress {
    protocol    = -1
    from_port   = 0
    to_port     = 0
    cidr_blocks = [aws_vpc.base.cidr_block]
    description = "Allow all traffic from base VPC"
  }

  egress {
    protocol    = -1
    from_port   = 0
    to_port     = 0
    cidr_blocks = [aws_vpc.base.cidr_block]
    description = "Allow all traffic to base VPC"
  }

  tags = {
    Name = "peer-default-sg"
    pike = "permissions"
  }
}

# Default security group for base VPC - Restrictive by default
resource "aws_default_security_group" "base" {
  vpc_id = aws_vpc.base.id

  # Allow traffic from peer VPC only
  ingress {
    protocol    = -1
    from_port   = 0
    to_port     = 0
    cidr_blocks = [aws_vpc.peer.cidr_block]
    description = "Allow all traffic from peer VPC"
  }

  egress {
    protocol    = -1
    from_port   = 0
    to_port     = 0
    cidr_blocks = [aws_vpc.peer.cidr_block]
    description = "Allow all traffic to peer VPC"
  }

  tags = {
    Name = "base-default-sg"
    pike = "permissions"
  }
}

# Outputs
output "peering_connection_id" {
  description = "The ID of the VPC Peering Connection"
  value       = aws_vpc_peering_connection.pike.id
}

output "peer_vpc_id" {
  description = "The ID of the peer VPC"
  value       = aws_vpc.peer.id
}

output "base_vpc_id" {
  description = "The ID of the base VPC"
  value       = aws_vpc.base.id
}
