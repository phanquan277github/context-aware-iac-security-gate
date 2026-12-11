terraform {
  required_version = ">= 1.3.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

# Use locals for consistent naming and tagging
locals {
  project_name = "secure-vpc"
  common_tags = {
    Project   = "secure-vpc"
    ManagedBy = "Terraform"
  }
}

# Security Control: Customer-managed KMS key for encrypting logs and other resources.
resource "aws_kms_key" "main" {
  description             = "KMS key for encrypting resources in ${local.project_name}"
  deletion_window_in_days = 10
  enable_key_rotation     = true
  tags                    = local.common_tags
}

# Security Control: CloudWatch Log Group for VPC Flow Logs with KMS encryption.
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc-flow-logs/${local.project_name}"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.main.arn
  tags              = local.common_tags
}

# Security Control: Least-privilege IAM Role and Policy for VPC Flow Logs.
data "aws_iam_policy_document" "vpc_flow_logs_assume_role" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["vpc-flow-logs.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "vpc_flow_logs" {
  name               = "${local.project_name}-flow-logs-role"
  assume_role_policy = data.aws_iam_policy_document.vpc_flow_logs_assume_role.json
  tags               = local.common_tags
}

data "aws_iam_policy_document" "vpc_flow_logs" {
  statement {
    effect = "Allow"
    actions = [
      "logs:CreateLogGroup",
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogGroups",
      "logs:DescribeLogStreams"
    ]
    # Security Control: Least-privilege access, scoped to the specific log group.
    resources = [aws_cloudwatch_log_group.vpc_flow_logs.arn]
  }
}

resource "aws_iam_role_policy" "vpc_flow_logs" {
  name   = "${local.project_name}-flow-logs-policy"
  role   = aws_iam_role.vpc_flow_logs.id
  policy = data.aws_iam_policy_document.vpc_flow_logs.json
}

resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags = merge(local.common_tags, {
    Name = "${local.project_name}-vpc"
  })
}

# Security Control: Enable VPC Flow Logs for traffic monitoring and analysis.
resource "aws_flow_log" "main" {
  log_destination_type = "cloud-watch-logs"
  log_destination      = aws_cloudwatch_log_group.vpc_flow_logs.arn
  iam_role_arn         = aws_iam_role.vpc_flow_logs.arn
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id

  tags = merge(local.common_tags, {
    Name = "${local.project_name}-flow-log"
  })
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id
  tags = merge(local.common_tags, {
    Name = "${local.project_name}-igw"
  })
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id
  tags = merge(local.common_tags, {
    Name = "${local.project_name}-public-rt"
  })
}

# Security Note: This route creates a path to the public internet via the Internet Gateway.
# Any subnet associated with this route table will be considered a "public subnet".
# Sensitive resources like databases or internal application servers should NOT be placed in such subnets.
# The user requested a route for a "specific CIDR block"; 0.0.0.0/0 is used here to represent all internet-bound traffic.
resource "aws_route" "public_internet" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.main.id
}
