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
  region = "us-east-1" # Specify your desired region
}

locals {
  tags = {
    ManagedBy = "Terraform"
  }
}

# --- Requester VPC (Peer) Resources ---

resource "aws_vpc" "peer" {
  cidr_block           = "10.0.0.0/24"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(
    local.tags,
    {
      Name = "peer-vpc"
    }
  )
}

# --- Accepter VPC (Base) Resources ---

resource "aws_vpc" "base" {
  cidr_block           = "10.1.0.0/24"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(
    local.tags,
    {
      Name = "base-vpc"
    }
  )
}

# --- VPC Peering Connection ---

resource "aws_vpc_peering_connection" "pike" {
  peer_vpc_id = aws_vpc.peer.id
  vpc_id      = aws_vpc.base.id
  auto_accept = true # Auto-accept connection as both VPCs are in the same account.

  tags = merge(
    local.tags,
    {
      Name = "pike-peering"
      pike = "permissions"
    }
  )
}

# --- Routing for VPC Peering ---

# Route from base VPC to peer VPC
resource "aws_route" "base_to_peer" {
  # Security: This route enables traffic from the base VPC to the peer VPC via the peering connection.
  route_table_id            = aws_vpc.base.main_route_table_id
  destination_cidr_block    = aws_vpc.peer.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}

# Route from peer VPC to base VPC
resource "aws_route" "peer_to_base" {
  # Security: This route enables traffic from the peer VPC to the base VPC via the peering connection.
  route_table_id            = aws_vpc.peer.main_route_table_id
  destination_cidr_block    = aws_vpc.base.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}

# --- Logging and Monitoring Resources ---

# CloudWatch log group for storing VPC flow logs
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc-flow-logs/peering-demo"
  retention_in_days = 90 # Security: Retain logs for a defined period for auditing.

  tags = merge(
    local.tags,
    {
      Name = "vpc-flow-logs-peering-demo"
    }
  )
}

# IAM Role that allows the VPC Flow Logs service to publish logs to CloudWatch
resource "aws_iam_role" "vpc_flow_logs_role" {
  name = "vpc-flow-logs-role-peering-demo"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "vpc-flow-logs.amazonaws.com"
        }
      },
    ]
  })

  tags = merge(
    local.tags,
    {
      Name = "vpc-flow-logs-role-peering-demo"
    }
  )
}

# Security: IAM policy with least privilege for VPC flow logs
resource "aws_iam_policy" "vpc_flow_logs_policy" {
  name   = "vpc-flow-logs-policy-peering-demo"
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
        Resource = "${aws_cloudwatch_log_group.vpc_flow_logs.arn}:*"
      },
    ]
  })
}

resource "aws_iam_role_policy_attachment" "vpc_flow_logs_attachment" {
  role       = aws_iam_role.vpc_flow_logs_role.name
  policy_arn = aws_iam_policy.vpc_flow_logs_policy.arn
}

# Security: Enable VPC Flow Logs for the "base" VPC for network traffic monitoring
resource "aws_flow_log" "base_vpc_flow_log" {
  iam_role_arn    = aws_iam_role.vpc_flow_logs_role.arn
  log_destination = aws_cloudwatch_log_group.vpc_flow_logs.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.base.id

  tags = merge(
    local.tags,
    {
      Name = "base-vpc-flow-log"
    }
  )
}

# Security: Enable VPC Flow Logs for the "peer" VPC for network traffic monitoring
resource "aws_flow_log" "peer_vpc_flow_log" {
  iam_role_arn    = aws_iam_role.vpc_flow_logs_role.arn
  log_destination = aws_cloudwatch_log_group.vpc_flow_logs.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.peer.id

  tags = merge(
    local.tags,
    {
      Name = "peer-vpc-flow-log"
    }
  )
}
