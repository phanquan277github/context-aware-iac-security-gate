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

# Data source to get current AWS account ID for tagging
data "aws_caller_identity" "current" {}

data "aws_region" "current" {}

# First VPC - "peer" with CIDR 10.0.0.0/24
resource "aws_vpc" "peer" {
  cidr_block           = "10.0.0.0/24"
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name        = "peer"
    Environment = "production"
    ManagedBy   = "terraform"
  }
}

# Second VPC - "base" with CIDR 10.1.0.0/24
resource "aws_vpc" "base" {
  cidr_block           = "10.0.0.0/24"
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name        = "base"
    Environment = "production"
    ManagedBy   = "terraform"
  }
}

# VPC Flow Logs for peer VPC - Security best practice for monitoring network traffic
resource "aws_flow_log" "peer" {
  iam_role_arn    = aws_iam_role.flow_log.arn
  log_destination = aws_cloudwatch_log_group.peer_flow_logs.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.peer.id

  tags = {
    Name        = "peer-flow-logs"
    Environment = "production"
    ManagedBy   = "terraform"
  }
}

# VPC Flow Logs for base VPC - Security best practice for monitoring network traffic
resource "aws_flow_log" "base" {
  iam_role_arn    = aws_iam_role.flow_log.arn
  log_destination = aws_cloudwatch_log_group.base_flow_logs.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.base.id

  tags = {
    Name        = "base-flow-logs"
    Environment = "production"
    ManagedBy   = "terraform"
  }
}

# CloudWatch Log Group for peer VPC flow logs with encryption
resource "aws_cloudwatch_log_group" "peer_flow_logs" {
  name              = "/aws/vpc-flow-logs/peer"
  retention_in_days = 365
  kms_key_id        = aws_kms_key.flow_logs.arn

  tags = {
    Name        = "peer-flow-logs"
    Environment = "production"
    ManagedBy   = "terraform"
  }
}

# CloudWatch Log Group for base VPC flow logs with encryption
resource "aws_cloudwatch_log_group" "base_flow_logs" {
  name              = "/aws/vpc-flow-logs/base"
  retention_in_days = 365
  kms_key_id        = aws_kms_key.flow_logs.arn

  tags = {
    Name        = "base-flow-logs"
    Environment = "production"
    ManagedBy   = "terraform"
  }
}

# KMS key for encrypting flow logs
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
            "kms:EncryptionContext:aws:logs:arn" = "arn:aws:logs:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:*"
          }
        }
      }
    ]
  })

  tags = {
    Name        = "flow-logs-kms-key"
    Environment = "production"
    ManagedBy   = "terraform"
  }
}

resource "aws_kms_alias" "flow_logs" {
  name          = "alias/vpc-flow-logs"
  target_key_id = aws_kms_key.flow_logs.key_id
}

# IAM role for VPC flow logs
resource "aws_iam_role" "flow_log" {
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
    Name        = "vpc-flow-log-role"
    Environment = "production"
    ManagedBy   = "terraform"
  }
}

# IAM policy for VPC flow logs - least privilege
resource "aws_iam_role_policy" "flow_log" {
  name = "vpc-flow-log-policy"
  role = aws_iam_role.flow_log.id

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

# VPC Peering Connection named "pike" connecting peer and base VPCs
resource "aws_vpc_peering_connection" "pike" {
  vpc_id      = aws_vpc.peer.id
  peer_vpc_id = aws_vpc.base.id
  auto_accept = true

  # Enable DNS resolution for peered VPCs - allows private DNS hostnames resolution
  accepter {
    allow_remote_vpc_dns_resolution = true
  }

  requester {
    allow_remote_vpc_dns_resolution = true
  }

  tags = {
    Name        = "pike"
    pike        = "permissions"
    Environment = "production"
    ManagedBy   = "terraform"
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
    Name        = "peer-route-table"
    Environment = "production"
    ManagedBy   = "terraform"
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
    Name        = "base-route-table"
    Environment = "production"
    ManagedBy   = "terraform"
  }
}

# Private subnet in peer VPC - resources should be placed in private subnets
resource "aws_subnet" "peer_private" {
  vpc_id                  = aws_vpc.peer.id
  cidr_block              = "10.0.0.0/26"
  map_public_ip_on_launch = false

  tags = {
    Name        = "peer-private-subnet"
    Environment = "production"
    ManagedBy   = "terraform"
  }
}

# Private subnet in base VPC - resources should be placed in private subnets
resource "aws_subnet" "base_private" {
  vpc_id                  = aws_vpc.base.id
  cidr_block              = "10.1.0.0/26"
  map_public_ip_on_launch = false

  tags = {
    Name        = "base-private-subnet"
    Environment = "production"
    ManagedBy   = "terraform"
  }
}

# Associate peer subnet with peer route table
resource "aws_route_table_association" "peer" {
  subnet_id      = aws_subnet.peer_private.id
  route_table_id = aws_route_table.peer.id
}

# Associate base subnet with base route table
resource "aws_route_table_association" "base" {
  subnet_id      = aws_subnet.base_private.id
  route_table_id = aws_route_table.base.id
}

# Default security group for peer VPC - restrictive by default
resource "aws_default_security_group" "peer" {
  vpc_id = aws_vpc.peer.id

  # No ingress or egress rules - deny all by default
  # Add specific rules as needed for your use case

  tags = {
    Name        = "peer-default-sg"
    Environment = "production"
    ManagedBy   = "terraform"
  }
}

# Default security group for base VPC - restrictive by default
resource "aws_default_security_group" "base" {
  vpc_id = aws_vpc.base.id

  # No ingress or egress rules - deny all by default
  # Add specific rules as needed for your use case

  tags = {
    Name        = "base-default-sg"
    Environment = "production"
    ManagedBy   = "terraform"
  }
}

# Network ACL for peer VPC - additional layer of security
resource "aws_network_acl" "peer" {
  vpc_id     = aws_vpc.peer.id
  subnet_ids = [aws_subnet.peer_private.id]

  # Allow inbound traffic from base VPC CIDR
  ingress {
    protocol   = -1
    rule_no    = 100
    action     = "allow"
    cidr_block = aws_vpc.base.cidr_block
    from_port  = 0
    to_port    = 0
  }

  # Allow outbound traffic to base VPC CIDR
  egress {
    protocol   = -1
    rule_no    = 100
    action     = "allow"
    cidr_block = aws_vpc.base.cidr_block
    from_port  = 0
    to_port    = 0
  }

  tags = {
    Name        = "peer-nacl"
    Environment = "production"
    ManagedBy   = "terraform"
  }
}

# Network ACL for base VPC - additional layer of security
resource "aws_network_acl" "base" {
  vpc_id     = aws_vpc.base.id
  subnet_ids = [aws_subnet.base_private.id]

  # Allow inbound traffic from peer VPC CIDR
  ingress {
    protocol   = -1
    rule_no    = 100
    action     = "allow"
    cidr_block = aws_vpc.peer.cidr_block
    from_port  = 0
    to_port    = 0
  }

  # Allow outbound traffic to peer VPC CIDR
  egress {
    protocol   = -1
    rule_no    = 100
    action     = "allow"
    cidr_block = aws_vpc.peer.cidr_block
    from_port  = 0
    to_port    = 0
  }

  tags = {
    Name        = "base-nacl"
    Environment = "production"
    ManagedBy   = "terraform"
  }
}
