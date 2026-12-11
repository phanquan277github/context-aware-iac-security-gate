terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

variable "aws_region" {
  description = "The AWS region to deploy resources in."
  type        = string
  default     = "us-east-1"
}

variable "peer_vpc_cidr" {
  description = "CIDR block for the peer VPC."
  type        = string
  default     = "10.0.0.0/24"
}

variable "base_vpc_cidr" {
  description = "CIDR block for the base VPC."
  type        = string
  default     = "10.1.0.0/24"
}

# Security Control: Resources are deployed into a private VPC, preventing public exposure by default.
resource "aws_vpc" "peer" {
  cidr_block           = var.peer_vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "peer"
  }
}

# Security Control: Resources are deployed into a private VPC, preventing public exposure by default.
resource "aws_vpc" "base" {
  cidr_block           = var.base_vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "base"
  }
}

# Security Control: Centralized logging for network traffic analysis and intrusion detection.
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "vpc-peering-flow-logs"
  retention_in_days = 90
  # KMS key can be added for enhanced encryption of logs at rest.
  # kms_key_id = var.kms_key_arn
}

# Security Control: Least-privilege IAM role for VPC Flow Logs to publish to CloudWatch.
data "aws_iam_policy_document" "flow_logs_assume_role" {
  statement {
    effect = "Allow"
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["vpc-flow-logs.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "flow_logs" {
  name               = "vpc-flow-logs-role"
  assume_role_policy = data.aws_iam_policy_document.flow_logs_assume_role.json
}

# Security Control: Least-privilege IAM policy granting only necessary permissions to the flow logs role.
data "aws_iam_policy_document" "flow_logs" {
  statement {
    effect = "Allow"
    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogStreams"
    ]
    resources = [aws_cloudwatch_log_group.vpc_flow_logs.arn]
  }
}

resource "aws_iam_role_policy" "flow_logs" {
  name   = "vpc-flow-logs-policy"
  role   = aws_iam_role.flow_logs.id
  policy = data.aws_iam_policy_document.flow_logs.json
}

# Security Control: Enable VPC Flow Logs for the peer VPC for comprehensive network traffic visibility.
resource "aws_flow_log" "peer" {
  iam_role_arn    = aws_iam_role.flow_logs.arn
  log_destination = aws_cloudwatch_log_group.vpc_flow_logs.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.peer.id

  depends_on = [aws_iam_role_policy.flow_logs]
}

# Security Control: Enable VPC Flow Logs for the base VPC for comprehensive network traffic visibility.
resource "aws_flow_log" "base" {
  iam_role_arn    = aws_iam_role.flow_logs.arn
  log_destination = aws_cloudwatch_log_group.vpc_flow_logs.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.base.id

  depends_on = [aws_iam_role_policy.flow_logs]
}

# Security Control: VPC Peering traffic is encrypted in transit within the AWS backbone.
resource "aws_vpc_peering_connection" "pike" {
  vpc_id      = aws_vpc.peer.id
  peer_vpc_id = aws_vpc.base.id
  auto_accept = true # For single-account setup. In multi-account, use aws_vpc_peering_connection_accepter.

  tags = {
    Name = "pike"
    pike = "permissions"
  }
}

# Security Control: Explicitly route traffic between peered VPCs. This acts as a network-level access control.
resource "aws_route" "peer_to_base" {
  route_table_id            = aws_vpc.peer.main_route_table_id
  destination_cidr_block    = aws_vpc.base.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}

# Security Control: Explicitly route traffic between peered VPCs. This acts as a network-level access control.
resource "aws_route" "base_to_peer" {
  route_table_id            = aws_vpc.base.main_route_table_id
  destination_cidr_block    = aws_vpc.peer.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}
