terraform {
  required_version = ">= 1.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1" # Specify your desired AWS region
}

# --------------- VPCs ---------------

# Base VPC (Requester)
resource "aws_vpc" "base" {
  cidr_block           = "10.1.0.0/24"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "base-vpc"
  }
}

# Peer VPC (Accepter)
resource "aws_vpc" "peer" {
  cidr_block           = "10.0.0.0/24"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "peer-vpc"
  }
}

# --------------- VPC Peering ---------------

resource "aws_vpc_peering_connection" "pike" {
  vpc_id      = aws_vpc.base.id
  peer_vpc_id = aws_vpc.peer.id
  auto_accept = true # Security: Auto-accept is safe as both VPCs are managed by the same Terraform configuration.

  tags = {
    Name = "pike"
    pike = "permissions"
  }
}

# --------------- Routing ---------------

# Route table for the base VPC
resource "aws_route_table" "base" {
  vpc_id = aws_vpc.base.id

  tags = {
    Name = "base-rt"
  }
}

# Route from base VPC to peer VPC
resource "aws_route" "base_to_peer" {
  route_table_id            = aws_route_table.base.id
  destination_cidr_block    = aws_vpc.peer.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}

# Route table for the peer VPC
resource "aws_route_table" "peer" {
  vpc_id = aws_vpc.peer.id

  tags = {
    Name = "peer-rt"
  }
}

# Route from peer VPC to base VPC
resource "aws_route" "peer_to_base" {
  route_table_id            = aws_route_table.peer.id
  destination_cidr_block    = aws_vpc.base.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}

# --------------- Logging & Monitoring ---------------

# Security: A CloudWatch Log Group for storing VPC Flow Logs.
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "vpc-peering-flow-logs"
  retention_in_days = 30 # Security: Set a reasonable retention period for log data.
}

# Security: IAM Role allowing the VPC Flow Logs service to publish logs to CloudWatch.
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
}

# Security: Least-privilege IAM policy for the flow logs role.
resource "aws_iam_role_policy" "vpc_flow_logs" {
  name = "vpc-flow-logs-policy"
  role = aws_iam_role.vpc_flow_logs.id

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

# Security: Enable VPC Flow Logs for the base VPC.
resource "aws_flow_log" "base_vpc" {
  iam_role_arn    = aws_iam_role.vpc_flow_logs.arn
  log_destination = aws_cloudwatch_log_group.vpc_flow_logs.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.base.id

  tags = {
    Name = "base-vpc-flow-log"
  }
}

# Security: Enable VPC Flow Logs for the peer VPC.
resource "aws_flow_log" "peer_vpc" {
  iam_role_arn    = aws_iam_role.vpc_flow_logs.arn
  log_destination = aws_cloudwatch_log_group.vpc_flow_logs.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.peer.id

  tags = {
    Name = "peer-vpc-flow-log"
  }
}
