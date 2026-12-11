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

# Data source to get current AWS account ID for VPC peering
data "aws_caller_identity" "current" {}

data "aws_region" "current" {}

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

# Correcting the CIDR for base VPC as per requirements
resource "aws_vpc" "base_corrected" {
  cidr_block           = "10.1.0.0/24"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "base"
    pike = "permissions"
  }
}

# VPC Peering Connection - "pike" connecting peer and base VPCs
resource "aws_vpc_peering_connection" "pike" {
  vpc_id      = aws_vpc.peer.id
  peer_vpc_id = aws_vpc.base_corrected.id
  peer_region = data.aws_region.current.name
  auto_accept = false

  tags = {
    Name = "pike"
    pike = "permissions"
  }
}

# Auto-accept the VPC peering connection (same account)
resource "aws_vpc_peering_connection_accepter" "pike_accepter" {
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
  auto_accept               = true

  tags = {
    Name = "pike"
    pike = "permissions"
  }
}

# VPC Peering Connection Options for requester (peer VPC)
resource "aws_vpc_peering_connection_options" "requester" {
  vpc_peering_connection_id = aws_vpc_peering_connection_accepter.pike_accepter.id

  requester {
    # Allow DNS resolution of private hostnames
    allow_remote_vpc_dns_resolution = true
  }
}

# VPC Peering Connection Options for accepter (base VPC)
resource "aws_vpc_peering_connection_options" "accepter" {
  vpc_peering_connection_id = aws_vpc_peering_connection_accepter.pike_accepter.id

  accepter {
    # Allow DNS resolution of private hostnames
    allow_remote_vpc_dns_resolution = true
  }
}

# Route table for peer VPC to route traffic to base VPC via peering
resource "aws_route_table" "peer" {
  vpc_id = aws_vpc.peer.id

  tags = {
    Name = "peer-route-table"
    pike = "permissions"
  }
}

resource "aws_route" "peer_to_base" {
  route_table_id            = aws_route_table.peer.id
  destination_cidr_block    = aws_vpc.base_corrected.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}

# Route table for base VPC to route traffic to peer VPC via peering
resource "aws_route_table" "base" {
  vpc_id = aws_vpc.base_corrected.id

  tags = {
    Name = "base-route-table"
    pike = "permissions"
  }
}

resource "aws_route" "base_to_peer" {
  route_table_id            = aws_route_table.base.id
  destination_cidr_block    = aws_vpc.peer.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}

# Network ACL for peer VPC - Restricts traffic to only peered VPC CIDR
resource "aws_network_acl" "peer" {
  vpc_id = aws_vpc.peer.id

  # Allow inbound traffic from base VPC
  ingress {
    protocol   = -1
    rule_no    = 100
    action     = "allow"
    cidr_block = aws_vpc.base_corrected.cidr_block
    from_port  = 0
    to_port    = 0
  }

  # Allow outbound traffic to base VPC
  egress {
    protocol   = -1
    rule_no    = 100
    action     = "allow"
    cidr_block = aws_vpc.base_corrected.cidr_block
    from_port  = 0
    to_port    = 0
  }

  tags = {
    Name = "peer-nacl"
    pike = "permissions"
  }
}

# Network ACL for base VPC - Restricts traffic to only peered VPC CIDR
resource "aws_network_acl" "base" {
  vpc_id = aws_vpc.base_corrected.id

  # Allow inbound traffic from peer VPC
  ingress {
    protocol   = -1
    rule_no    = 100
    action     = "allow"
    cidr_block = aws_vpc.peer.cidr_block
    from_port  = 0
    to_port    = 0
  }

  # Allow outbound traffic to peer VPC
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

# VPC Flow Logs for peer VPC - Security monitoring
resource "aws_cloudwatch_log_group" "peer_flow_logs" {
  name              = "/aws/vpc/peer-flow-logs"
  retention_in_days = 90

  tags = {
    Name = "peer-flow-logs"
    pike = "permissions"
  }
}

resource "aws_flow_log" "peer" {
  vpc_id                   = aws_vpc.peer.id
  traffic_type             = "ALL"
  log_destination_type     = "cloud-watch-logs"
  log_destination          = aws_cloudwatch_log_group.peer_flow_logs.arn
  iam_role_arn             = aws_iam_role.vpc_flow_logs.arn
  max_aggregation_interval = 60

  tags = {
    Name = "peer-flow-log"
    pike = "permissions"
  }
}

# VPC Flow Logs for base VPC - Security monitoring
resource "aws_cloudwatch_log_group" "base_flow_logs" {
  name              = "/aws/vpc/base-flow-logs"
  retention_in_days = 90

  tags = {
    Name = "base-flow-logs"
    pike = "permissions"
  }
}

resource "aws_flow_log" "base" {
  vpc_id                   = aws_vpc.base_corrected.id
  traffic_type             = "ALL"
  log_destination_type     = "cloud-watch-logs"
  log_destination          = aws_cloudwatch_log_group.base_flow_logs.arn
  iam_role_arn             = aws_iam_role.vpc_flow_logs.arn
  max_aggregation_interval = 60

  tags = {
    Name = "base-flow-log"
    pike = "permissions"
  }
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
        Effect = "Allow"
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

# Outputs
output "peer_vpc_id" {
  description = "ID of the peer VPC"
  value       = aws_vpc.peer.id
}

output "base_vpc_id" {
  description = "ID of the base VPC"
  value       = aws_vpc.base_corrected.id
}

output "vpc_peering_connection_id" {
  description = "ID of the VPC peering connection"
  value       = aws_vpc_peering_connection.pike.id
}

output "vpc_peering_connection_status" {
  description = "Status of the VPC peering connection"
  value       = aws_vpc_peering_connection_accepter.pike_accepter.accept_status
}
