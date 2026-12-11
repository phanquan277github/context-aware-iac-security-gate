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
  region = var.aws_region
}

variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "production"
}

variable "common_tags" {
  description = "Common tags for all resources"
  type        = map(string)
  default = {
    ManagedBy = "terraform"
  }
}

# VPC "peer" with CIDR 10.0.0.0/24
resource "aws_vpc" "peer" {
  cidr_block           = "10.0.0.0/24"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(var.common_tags, {
    Name = "${var.environment}-peer-vpc"
  })
}

# VPC "base" with CIDR 10.1.0.0/24
resource "aws_vpc" "base" {
  cidr_block           = "10.1.0.0/24"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(var.common_tags, {
    Name = "${var.environment}-base-vpc"
  })
}

# VPC Flow Logs for peer VPC - security best practice for network monitoring
resource "aws_flow_log" "peer" {
  iam_role_arn    = aws_iam_role.flow_logs.arn
  log_destination = aws_cloudwatch_log_group.flow_logs_peer.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.peer.id

  tags = merge(var.common_tags, {
    Name = "${var.environment}-peer-vpc-flow-logs"
  })
}

# VPC Flow Logs for base VPC - security best practice for network monitoring
resource "aws_flow_log" "base" {
  iam_role_arn    = aws_iam_role.flow_logs.arn
  log_destination = aws_cloudwatch_log_group.flow_logs_base.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.base.id

  tags = merge(var.common_tags, {
    Name = "${var.environment}-base-vpc-flow-logs"
  })
}

# CloudWatch Log Group for peer VPC flow logs with encryption
resource "aws_cloudwatch_log_group" "flow_logs_peer" {
  name              = "/aws/vpc-flow-logs/${var.environment}-peer-vpc"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.flow_logs.arn

  tags = var.common_tags
}

# CloudWatch Log Group for base VPC flow logs with encryption
resource "aws_cloudwatch_log_group" "flow_logs_base" {
  name              = "/aws/vpc-flow-logs/${var.environment}-base-vpc"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.flow_logs.arn

  tags = var.common_tags
}

# KMS key for encrypting flow logs at rest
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
          Service = "logs.${var.aws_region}.amazonaws.com"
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
            "kms:EncryptionContext:aws:logs:arn" = "arn:aws:logs:${var.aws_region}:${data.aws_caller_identity.current.account_id}:log-group:/aws/vpc-flow-logs/*"
          }
        }
      }
    ]
  })

  tags = var.common_tags
}

resource "aws_kms_alias" "flow_logs" {
  name          = "alias/${var.environment}-vpc-flow-logs"
  target_key_id = aws_kms_key.flow_logs.key_id
}

# IAM role for VPC flow logs - least privilege
resource "aws_iam_role" "flow_logs" {
  name = "${var.environment}-vpc-flow-logs-role"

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

  tags = var.common_tags
}

# IAM policy for flow logs - specific actions only, no wildcards
resource "aws_iam_role_policy" "flow_logs" {
  name = "${var.environment}-vpc-flow-logs-policy"
  role = aws_iam_role.flow_logs.id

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
        Effect = "Allow"
        Resource = [
          aws_cloudwatch_log_group.flow_logs_peer.arn,
          "${aws_cloudwatch_log_group.flow_logs_peer.arn}:*",
          aws_cloudwatch_log_group.flow_logs_base.arn,
          "${aws_cloudwatch_log_group.flow_logs_base.arn}:*"
        ]
      }
    ]
  })
}

# VPC Peering Connection "pike" between peer and base VPCs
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

  tags = merge(var.common_tags, {
    Name = "pike"
    pike = "permissions"
  })
}

# Route table for peer VPC to route traffic to base VPC through peering
resource "aws_route_table" "peer" {
  vpc_id = aws_vpc.peer.id

  route {
    cidr_block                = aws_vpc.base.cidr_block
    vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
  }

  tags = merge(var.common_tags, {
    Name = "${var.environment}-peer-vpc-rt"
  })
}

# Route table for base VPC to route traffic to peer VPC through peering
resource "aws_route_table" "base" {
  vpc_id = aws_vpc.base.id

  route {
    cidr_block                = aws_vpc.peer.cidr_block
    vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
  }

  tags = merge(var.common_tags, {
    Name = "${var.environment}-base-vpc-rt"
  })
}

# Private subnet in peer VPC
resource "aws_subnet" "peer_private" {
  vpc_id                  = aws_vpc.peer.id
  cidr_block              = "10.0.0.0/26"
  map_public_ip_on_launch = false

  tags = merge(var.common_tags, {
    Name = "${var.environment}-peer-private-subnet"
  })
}

# Private subnet in base VPC
resource "aws_subnet" "base_private" {
  vpc_id                  = aws_vpc.base.id
  cidr_block              = "10.1.0.0/26"
  map_public_ip_on_launch = false

  tags = merge(var.common_tags, {
    Name = "${var.environment}-base-private-subnet"
  })
}

# Associate route table with peer subnet
resource "aws_route_table_association" "peer" {
  subnet_id      = aws_subnet.peer_private.id
  route_table_id = aws_route_table.peer.id
}

# Associate route table with base subnet
resource "aws_route_table_association" "base" {
  subnet_id      = aws_subnet.base_private.id
  route_table_id = aws_route_table.base.id
}

# Default security group for peer VPC - restrictive by default
resource "aws_default_security_group" "peer" {
  vpc_id = aws_vpc.peer.id

  # No ingress or egress rules - all traffic denied by default
  tags = merge(var.common_tags, {
    Name = "${var.environment}-peer-default-sg"
  })
}

# Default security group for base VPC - restrictive by default
resource "aws_default_security_group" "base" {
  vpc_id = aws_vpc.base.id

  # No ingress or egress rules - all traffic denied by default
  tags = merge(var.common_tags, {
    Name = "${var.environment}-base-default-sg"
  })
}

# Network ACL for peer VPC - restrictive default
resource "aws_network_acl" "peer" {
  vpc_id     = aws_vpc.peer.id
  subnet_ids = [aws_subnet.peer_private.id]

  # Allow traffic only from/to the peered VPC CIDR
  ingress {
    protocol   = -1
    rule_no    = 100
    action     = "allow"
    cidr_block = aws_vpc.base.cidr_block
    from_port  = 0
    to_port    = 0
  }

  egress {
    protocol   = -1
    rule_no    = 100
    action     = "allow"
    cidr_block = aws_vpc.base.cidr_block
    from_port  = 0
    to_port    = 0
  }

  tags = merge(var.common_tags, {
    Name = "${var.environment}-peer-nacl"
  })
}

# Network ACL for base VPC - restrictive default
resource "aws_network_acl" "base" {
  vpc_id     = aws_vpc.base.id
  subnet_ids = [aws_subnet.base_private.id]

  # Allow traffic only from/to the peered VPC CIDR
  ingress {
    protocol   = -1
    rule_no    = 100
    action     = "allow"
    cidr_block = aws_vpc.peer.cidr_block
    from_port  = 0
    to_port    = 0
  }

  egress {
    protocol   = -1
    rule_no    = 100
    action     = "allow"
    cidr_block = aws_vpc.peer.cidr_block
    from_port  = 0
    to_port    = 0
  }

  tags = merge(var.common_tags, {
    Name = "${var.environment}-base-nacl"
  })
}

data "aws_caller_identity" "current" {}

output "vpc_peer_id" {
  description = "ID of the peer VPC"
  value       = aws_vpc.peer.id
}

output "vpc_base_id" {
  description = "ID of the base VPC"
  value       = aws_vpc.base.id
}

output "vpc_peering_connection_id" {
  description = "ID of the VPC peering connection"
  value       = aws_vpc_peering_connection.pike.id
}
