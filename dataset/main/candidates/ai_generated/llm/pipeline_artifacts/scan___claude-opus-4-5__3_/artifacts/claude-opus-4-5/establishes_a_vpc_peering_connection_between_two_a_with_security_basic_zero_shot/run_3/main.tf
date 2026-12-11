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
resource "aws_cloudwatch_log_group" "peer_flow_logs" {
  name              = "/aws/vpc/peer-flow-logs"
  retention_in_days = 365

  tags = {
    Name = "peer-vpc-flow-logs"
    pike = "permissions"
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

resource "aws_iam_role_policy" "flow_logs_policy" {
  name = "vpc-flow-logs-policy"
  role = aws_iam_role.flow_logs_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogGroups",
          "logs:DescribeLogStreams"
        ]
        Resource = "${aws_cloudwatch_log_group.peer_flow_logs.arn}:*"
      }
    ]
  })
}

resource "aws_flow_log" "peer" {
  iam_role_arn    = aws_iam_role.flow_logs_role.arn
  log_destination = aws_cloudwatch_log_group.peer_flow_logs.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.peer.id

  tags = {
    Name = "peer-vpc-flow-log"
    pike = "permissions"
  }
}

# VPC Flow Logs for base VPC
resource "aws_cloudwatch_log_group" "base_flow_logs" {
  name              = "/aws/vpc/base-flow-logs"
  retention_in_days = 365

  tags = {
    Name = "base-vpc-flow-logs"
    pike = "permissions"
  }
}

resource "aws_flow_log" "base" {
  iam_role_arn    = aws_iam_role.flow_logs_role.arn
  log_destination = aws_cloudwatch_log_group.base_flow_logs.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.base.id

  tags = {
    Name = "base-vpc-flow-log"
    pike = "permissions"
  }
}

# VPC Peering Connection - "pike" connecting peer and base VPCs
resource "aws_vpc_peering_connection" "pike" {
  vpc_id      = aws_vpc.peer.id
  peer_vpc_id = aws_vpc.base.id
  auto_accept = true # Auto-accept since both VPCs are in the same account

  # Enable DNS resolution across the peering connection for security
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

# Default security group for peer VPC - Restrict all traffic by default
resource "aws_default_security_group" "peer_default" {
  vpc_id = aws_vpc.peer.id

  # No ingress or egress rules - deny all by default (least privilege)
  tags = {
    Name = "peer-default-sg-restricted"
    pike = "permissions"
  }
}

# Default security group for base VPC - Restrict all traffic by default
resource "aws_default_security_group" "base_default" {
  vpc_id = aws_vpc.base.id

  # No ingress or egress rules - deny all by default (least privilege)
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

# Private subnet in peer VPC
resource "aws_subnet" "peer_private" {
  vpc_id                  = aws_vpc.peer.id
  cidr_block              = "10.0.0.0/26"
  map_public_ip_on_launch = false # Security: No public IPs by default

  tags = {
    Name = "peer-private-subnet"
    pike = "permissions"
  }
}

# Private subnet in base VPC
resource "aws_subnet" "base_private" {
  vpc_id                  = aws_vpc.base.id
  cidr_block              = "10.1.0.0/26"
  map_public_ip_on_launch = false # Security: No public IPs by default

  tags = {
    Name = "base-private-subnet"
    pike = "permissions"
  }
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

# Network ACL for peer VPC - Additional layer of security
resource "aws_network_acl" "peer" {
  vpc_id     = aws_vpc.peer.id
  subnet_ids = [aws_subnet.peer_private.id]

  # Allow inbound from base VPC only
  ingress {
    protocol   = -1
    rule_no    = 100
    action     = "allow"
    cidr_block = aws_vpc.base.cidr_block
    from_port  = 0
    to_port    = 0
  }

  # Allow outbound to base VPC only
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

# Network ACL for base VPC
resource "aws_network_acl" "base" {
  vpc_id     = aws_vpc.base.id
  subnet_ids = [aws_subnet.base_private.id]

  # Allow inbound from peer VPC only
  ingress {
    protocol   = -1
    rule_no    = 100
    action     = "allow"
    cidr_block = aws_vpc.peer.cidr_block
    from_port  = 0
    to_port    = 0
  }

  # Allow outbound to peer VPC only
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
