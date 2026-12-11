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

variable "aws_region" {
  description = "AWS region for the infrastructure."
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "The deployment environment name (e.g., prod, dev)."
  type        = string
  default     = "dev"
}

variable "vpc_cidr" {
  description = "The CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "log_retention_days" {
  description = "Number of days to retain VPC flow logs."
  type        = number
  default     = 90
}

variable "common_tags" {
  description = "A map of tags to assign to all resources."
  type        = map(string)
  default = {
    Terraform   = "true"
    Environment = "dev"
  }
}

# KMS key for encrypting CloudWatch logs
resource "aws_kms_key" "flow_logs_key" {
  description             = "KMS key for encrypting VPC Flow Logs"
  enable_key_rotation     = true
  deletion_window_in_days = 10

  tags = merge(var.common_tags, {
    Name = "${var.environment}-flow-logs-key"
  })
}

# CloudWatch Log Group for VPC Flow Logs
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc-flow-logs/${var.environment}"
  retention_in_days = var.log_retention_days

  # Encryption: Encrypt logs at rest using a customer-managed KMS key
  kms_key_id = aws_kms_key.flow_logs_key.arn

  tags = merge(var.common_tags, {
    Name = "${var.environment}-vpc-flow-logs"
  })
}

# IAM Policy for VPC Flow Logs
data "aws_iam_policy_document" "flow_logs_assume_role" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["vpc-flow-logs.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "flow_logs_role" {
  name               = "${var.environment}-vpc-flow-logs-role"
  assume_role_policy = data.aws_iam_policy_document.flow_logs_assume_role.json
  tags               = var.common_tags
}

# Access Controls: Least-privilege IAM policy for VPC Flow Logs
data "aws_iam_policy_document" "flow_logs_policy" {
  statement {
    sid    = "AllowFlowLogsToWriteToCloudWatch"
    effect = "Allow"
    actions = [
      "logs:CreateLogGroup",
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogGroups",
      "logs:DescribeLogStreams"
    ]
    # Resource is scoped to the specific log group
    resources = ["${aws_cloudwatch_log_group.vpc_flow_logs.arn}:*"]
  }
}

resource "aws_iam_policy" "flow_logs_policy" {
  name   = "${var.environment}-vpc-flow-logs-policy"
  policy = data.aws_iam_policy_document.flow_logs_policy.json
}

resource "aws_iam_role_policy_attachment" "flow_logs_attachment" {
  role       = aws_iam_role.flow_logs_role.name
  policy_arn = aws_iam_policy.flow_logs_policy.arn
}

resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(var.common_tags, {
    Name = "${var.environment}-vpc"
  })
}

# Logging: Enable VPC Flow Logs for traffic monitoring and security analysis
resource "aws_flow_log" "main_vpc_flow_log" {
  iam_role_arn         = aws_iam_role.flow_logs_role.arn
  log_destination_type = "cloud-watch-logs"
  log_group_name       = aws_cloudwatch_log_group.vpc_flow_logs.name
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id

  tags = merge(var.common_tags, {
    Name = "${var.environment}-vpc-flow-log"
  })
}

resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.main.id

  tags = merge(var.common_tags, {
    Name = "${var.environment}-igw"
  })
}

# A custom route table for public subnets
resource "aws_route_table" "public_rt" {
  vpc_id = aws_vpc.main.id

  tags = merge(var.common_tags, {
    Name = "${var.environment}-public-rt"
  })
}

# No Public Exposure: This route directs all outbound traffic to the Internet Gateway.
# It should ONLY be associated with public subnets.
# Compute and data resources should be in private subnets with a different route table.
resource "aws_route" "internet_access" {
  route_table_id         = aws_route_table.public_rt.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.igw.id

  # This depends on the IGW being available.
  depends_on = [aws_internet_gateway.igw]
}
