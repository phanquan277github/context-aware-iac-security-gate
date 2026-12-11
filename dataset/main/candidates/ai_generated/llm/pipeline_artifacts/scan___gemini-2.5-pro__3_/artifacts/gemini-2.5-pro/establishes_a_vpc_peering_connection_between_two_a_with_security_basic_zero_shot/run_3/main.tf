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

#------------------------------------------------------------------------------
# VPC and Peering Resources
#------------------------------------------------------------------------------

resource "aws_vpc" "peer" {
  cidr_block           = "10.0.0.0/24"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name      = "peer-vpc"
    ManagedBy = "Terraform"
  }
}

resource "aws_vpc" "base" {
  cidr_block           = "10.1.0.0/24"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name      = "base-vpc"
    ManagedBy = "Terraform"
  }
}

resource "aws_vpc_peering_connection" "pike" {
  peer_vpc_id = aws_vpc.peer.id
  vpc_id      = aws_vpc.base.id
  auto_accept = true # Automatically accept the peering connection as both VPCs are in the same account

  # Comment: Traffic over a VPC peering connection is encrypted by AWS.
  # This provides encryption-in-transit within the AWS network backbone.
  tags = {
    Name        = "pike"
    pike        = "permissions"
    Side        = "Requester"
    ManagedBy   = "Terraform"
    Description = "Peering connection between base and peer VPCs"
  }
}

#------------------------------------------------------------------------------
# Routing to enable communication over the peering connection
#------------------------------------------------------------------------------

resource "aws_route" "base_to_peer" {
  route_table_id            = aws_vpc.base.main_route_table_id
  destination_cidr_block    = aws_vpc.peer.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id

  # Comment: This route allows resources in the 'base' VPC to reach the 'peer' VPC.
}

resource "aws_route" "peer_to_base" {
  route_table_id            = aws_vpc.peer.main_route_table_id
  destination_cidr_block    = aws_vpc.base.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id

  # Comment: This route allows resources in the 'peer' VPC to reach the 'base' VPC.
}

#------------------------------------------------------------------------------
# Logging and Monitoring (VPC Flow Logs)
#------------------------------------------------------------------------------

# Comment: VPC Flow Logs are enabled to capture information about IP traffic
# going to and from network interfaces in the VPCs for security monitoring and analysis.

resource "aws_cloudwatch_log_group" "base_vpc_flow_logs" {
  name              = "/aws/vpcflowlogs/base-vpc"
  retention_in_days = 90 # Set a log retention period for compliance.

  tags = {
    Name      = "base-vpc-flow-logs"
    ManagedBy = "Terraform"
  }
}

resource "aws_cloudwatch_log_group" "peer_vpc_flow_logs" {
  name              = "/aws/vpcflowlogs/peer-vpc"
  retention_in_days = 90 # Set a log retention period for compliance.

  tags = {
    Name      = "peer-vpc-flow-logs"
    ManagedBy = "Terraform"
  }
}

resource "aws_iam_role" "vpc_flow_logs_role" {
  name = "vpc-flow-logs-role"

  assume_role_policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Sid    = ""
        Principal = {
          Service = "vpc-flow-logs.amazonaws.com"
        }
      },
    ]
  })

  tags = {
    Name      = "vpc-flow-logs-role"
    ManagedBy = "Terraform"
  }
}

resource "aws_iam_role_policy" "vpc_flow_logs_policy" {
  name = "vpc-flow-logs-policy"
  role = aws_iam_role.vpc_flow_logs_role.id

  # Comment: This least-privilege IAM policy allows the service to write logs
  # to CloudWatch, but nothing more.
  policy = jsonencode({
    Version   = "2012-10-17"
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
        Resource = "*" # As per AWS documentation, this must be '*'
      },
    ]
  })
}

resource "aws_flow_log" "base_vpc_flow_log" {
  iam_role_arn    = aws_iam_role.vpc_flow_logs_role.arn
  log_destination = aws_cloudwatch_log_group.base_vpc_flow_logs.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.base.id

  tags = {
    Name      = "base-vpc-flow-log"
    ManagedBy = "Terraform"
  }
}

resource "aws_flow_log" "peer_vpc_flow_log" {
  iam_role_arn    = aws_iam_role.vpc_flow_logs_role.arn
  log_destination = aws_cloudwatch_log_group.peer_vpc_flow_logs.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.peer.id

  tags = {
    Name      = "peer-vpc-flow-log"
    ManagedBy = "Terraform"
  }
}
