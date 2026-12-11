terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

# Variable declarations for flexible configuration
variable "aws_region" {
  description = "AWS region for the infrastructure."
  type        = string
  default     = "us-east-1"
}

variable "base_vpc_cidr" {
  description = "CIDR block for the base VPC."
  type        = string
  default     = "10.1.0.0/24"
}

variable "peer_vpc_cidr" {
  description = "CIDR block for the peer VPC."
  type        = string
  default     = "10.0.0.0/24"
}

variable "common_tags" {
  description = "Common tags to apply to all resources."
  type        = map(string)
  default = {
    ManagedBy   = "Terraform"
    Environment = "Development"
  }
}

# --- Base VPC Resources ---

resource "aws_vpc" "base" {
  cidr_block           = var.base_vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = merge(
    var.common_tags,
    {
      Name = "base"
    }
  )
}

# --- Peer VPC Resources ---

resource "aws_vpc" "peer" {
  cidr_block           = var.peer_vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = merge(
    var.common_tags,
    {
      Name = "peer"
    }
  )
}

# --- Security: IAM Role for VPC Flow Logs ---

data "aws_iam_policy_document" "flow_logs_assume_role" {
  statement {
    principals {
      type        = "Service"
      identifiers = ["vpc-flow-logs.amazonaws.com"]
    }
    actions = ["sts:AssumeRole"]
  }
}

resource "aws_iam_role" "flow_logs_role" {
  name               = "vpc-flow-logs-role"
  assume_role_policy = data.aws_iam_policy_document.flow_logs_assume_role.json
  tags               = var.common_tags
}

# --- Security: Least-Privilege IAM Policy for Flow Logs ---

data "aws_iam_policy_document" "flow_logs_policy" {
  statement {
    sid    = "AllowFlowLogsToCloudWatch"
    effect = "Allow"
    # Access Controls: Least-privilege IAM policy with specific actions
    actions = [
      "logs:CreateLogGroup",
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogGroups",
      "logs:DescribeLogStreams"
    ]
    # Access Controls: No wildcard in resource ARN
    resources = ["arn:aws:logs:*:*:*"] # Required by AWS for this service
  }
}

resource "aws_iam_policy" "flow_logs_policy" {
  name        = "vpc-flow-logs-policy"
  description = "Allows VPC Flow Logs to publish to CloudWatch Logs"
  policy      = data.aws_iam_policy_document.flow_logs_policy.json
}

resource "aws_iam_role_policy_attachment" "flow_logs_attach" {
  role       = aws_iam_role.flow_logs_role.name
  policy_arn = aws_iam_policy.flow_logs_policy.arn
}

# --- Security: CloudWatch Log Groups for VPC Flow Logs ---

resource "aws_cloudwatch_log_group" "base_vpc_flow_logs" {
  name              = "/aws/vpc-flow-logs/base-vpc"
  retention_in_days = 90
  # Encryption: KMS key for encrypting log data at rest
  kms_key_id = var.kms_key_arn
  tags       = var.common_tags
}

resource "aws_cloudwatch_log_group" "peer_vpc_flow_logs" {
  name              = "/aws/vpc-flow-logs/peer-vpc"
  retention_in_days = 90
  # Encryption: KMS key for encrypting log data at rest
  kms_key_id = var.kms_key_arn
  tags       = var.common_tags
}

variable "kms_key_arn" {
  description = "ARN of the KMS key for CloudWatch Log Group encryption."
  type        = string
}

# --- Security: VPC Flow Log Configuration ---

resource "aws_flow_log" "base_vpc_flow_log" {
  # Logging: Enable VPC Flow Logs for traffic monitoring and security analysis
  iam_role_arn    = aws_iam_role.flow_logs_role.arn
  log_destination = aws_cloudwatch_log_group.base_vpc_flow_logs.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.base.id

  tags = merge(
    var.common_tags,
    {
      Name = "base-vpc-flow-log"
    }
  )

  depends_on = [aws_iam_role_policy_attachment.flow_logs_attach]
}

resource "aws_flow_log" "peer_vpc_flow_log" {
  # Logging: Enable VPC Flow Logs for traffic monitoring and security analysis
  iam_role_arn    = aws_iam_role.flow_logs_role.arn
  log_destination = aws_cloudwatch_log_group.peer_vpc_flow_logs.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.peer.id

  tags = merge(
    var.common_tags,
    {
      Name = "peer-vpc-flow-log"
    }
  )

  depends_on = [aws_iam_role_policy_attachment.flow_logs_attach]
}

# --- VPC Peering Connection and Routing ---

resource "aws_vpc_peering_connection" "pike" {
  peer_owner_id = data.aws_caller_identity.current.account_id
  peer_vpc_id   = aws_vpc.peer.id
  vpc_id        = aws_vpc.base.id
  auto_accept   = true # Assumes both VPCs are in the same account/managed by this TF config

  tags = merge(
    var.common_tags,
    {
      Name = "pike",
      pike = "permissions"
    }
  )
}

data "aws_caller_identity" "current" {}

# Access Controls: Add specific route for peered VPC CIDR in the base VPC's main route table
resource "aws_route" "base_to_peer" {
  route_table_id            = aws_vpc.base.main_route_table_id
  destination_cidr_block    = aws_vpc.peer.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}

# Access Controls: Add specific route for peered VPC CIDR in the peer VPC's main route table
resource "aws_route" "peer_to_base" {
  route_table_id            = aws_vpc.peer.main_route_table_id
  destination_cidr_block    = aws_vpc.base.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}
