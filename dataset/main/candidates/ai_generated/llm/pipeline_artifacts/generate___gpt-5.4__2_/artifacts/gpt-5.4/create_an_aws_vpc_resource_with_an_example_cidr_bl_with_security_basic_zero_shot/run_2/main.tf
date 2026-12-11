terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"

  default_tags {
    tags = {
      Name        = "secure-example-vpc"
      Environment = "example"
      ManagedBy   = "terraform"
    }
  }
}

data "aws_availability_zones" "available" {
  state = "available"
}

resource "aws_vpc" "secure_example" {
  cidr_block                       = "10.0.0.0/16"
  assign_generated_ipv6_cidr_block = true
  enable_dns_support               = true
  enable_dns_hostnames             = true

  tags = {
    Name = "secure-example-vpc"
  }
}

resource "aws_flow_log" "vpc" {
  log_destination_type = "cloud-watch-logs"
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.secure_example.id

  log_destination = aws_cloudwatch_log_group.vpc_flow_logs.arn
  iam_role_arn    = aws_iam_role.vpc_flow_logs.arn

  tags = {
    Name = "secure-example-vpc-flow-logs"
  }
}

resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc/secure-example-vpc/flow-logs"
  retention_in_days = 90

  # Encrypt flow logs at rest with a customer-managed KMS key
  kms_key_id = aws_kms_key.vpc_logs.arn

  tags = {
    Name = "secure-example-vpc-flow-logs"
  }
}

resource "aws_kms_key" "vpc_logs" {
  description             = "KMS key for VPC flow logs encryption"
  deletion_window_in_days = 30
  enable_key_rotation     = true

  tags = {
    Name = "secure-example-vpc-logs-kms"
  }
}

resource "aws_kms_alias" "vpc_logs" {
  name          = "alias/secure-example-vpc-logs"
  target_key_id = aws_kms_key.vpc_logs.key_id
}

data "aws_iam_policy_document" "vpc_flow_logs_assume_role" {
  statement {
    sid     = "AllowVPFFlowLogsServiceAssumeRole"
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["vpc-flow-logs.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "vpc_flow_logs" {
  name               = "secure-example-vpc-flow-logs-role"
  assume_role_policy = data.aws_iam_policy_document.vpc_flow_logs_assume_role.json

  tags = {
    Name = "secure-example-vpc-flow-logs-role"
  }
}

data "aws_iam_policy_document" "vpc_flow_logs" {
  statement {
    sid    = "AllowWriteToCloudWatchLogs"
    effect = "Allow"
    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogGroups",
      "logs:DescribeLogStreams"
    ]
    resources = [
      aws_cloudwatch_log_group.vpc_flow_logs.arn,
      "${aws_cloudwatch_log_group.vpc_flow_logs.arn}:*"
    ]
  }
}

resource "aws_iam_role_policy" "vpc_flow_logs" {
  name   = "secure-example-vpc-flow-logs-policy"
  role   = aws_iam_role.vpc_flow_logs.id
  policy = data.aws_iam_policy_document.vpc_flow_logs.json
}
