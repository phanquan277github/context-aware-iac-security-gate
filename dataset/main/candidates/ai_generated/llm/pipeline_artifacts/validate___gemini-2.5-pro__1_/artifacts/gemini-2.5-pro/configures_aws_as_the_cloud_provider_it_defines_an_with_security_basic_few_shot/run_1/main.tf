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

variable "environment" {
  description = "The deployment environment name (e.g., prod, dev)."
  type        = string
  default     = "security-demo"
}

variable "vpc_cidr_block" {
  description = "The CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "nacl_allowed_cidr" {
  description = "The CIDR block allowed by the Network ACL."
  type        = string
  default     = "10.3.0.0/18"
}

variable "common_tags" {
  description = "A map of tags to assign to all resources."
  type        = map(string)
  default = {
    ManagedBy   = "Terraform"
    Environment = "security-demo"
  }
}

# Security Control: KMS key for encrypting logs at rest.
resource "aws_kms_key" "flow_logs_key" {
  description             = "KMS key for encrypting VPC flow logs"
  deletion_window_in_days = 7
  enable_key_rotation     = true

  tags = var.common_tags
}

# Security Control: Centralized logging for network traffic.
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc-flow-logs/${var.environment}"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.flow_logs_key.arn # Encryption at rest

  tags = var.common_tags
}

# Security Control: Least-privilege IAM Role for Flow Logs service.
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
  name               = "${var.environment}-flow-logs-role"
  assume_role_policy = data.aws_iam_policy_document.flow_logs_assume_role.json
  tags               = var.common_tags
}

# Security Control: Least-privilege IAM Policy, no wildcards.
data "aws_iam_policy_document" "flow_logs_policy" {
  statement {
    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogStreams"
    ]
    effect    = "Allow"
    resources = [aws_cloudwatch_log_group.vpc_flow_logs.arn] # Scoped to the specific log group
  }
}

resource "aws_iam_role_policy" "flow_logs_policy" {
  name   = "${var.environment}-flow-logs-policy"
  role   = aws_iam_role.flow_logs_role.id
  policy = data.aws_iam_policy_document.flow_logs_policy.json
}

# Main VPC resource.
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr_block
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = merge(var.common_tags, {
    Name = "${var.environment}-vpc"
  })
}

# Security Control: Enable VPC Flow Logs for network traffic visibility and monitoring.
resource "aws_flow_log" "main" {
  log_destination_type = "cloudwatch-logs"
  log_destination      = aws_cloudwatch_log_group.vpc_flow_logs.arn
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id
  iam_role_arn         = aws_iam_role.flow_logs_role.arn

  # Encryption is handled by the destination CloudWatch Log Group's KMS key.
  tags = var.common_tags
}

# Security Control: Custom Network ACL for granular, stateless traffic control.
resource "aws_network_acl" "main" {
  vpc_id = aws_vpc.main.id

  tags = merge(var.common_tags, {
    Name = "${var.environment}-main-nacl"
  })
}

# Security Control: Least-privilege ingress rule allowing only required traffic.
resource "aws_network_acl_rule" "ingress_http" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  egress         = false
  protocol       = "tcp" # 6 for TCP
  rule_action    = "allow"
  cidr_block     = var.nacl_allowed_cidr
  from_port      = 80
  to_port        = 80
}

# Security Control: Least-privilege egress rule allowing only required traffic.
resource "aws_network_acl_rule" "egress_https" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  egress         = true
  protocol       = "tcp" # 6 for TCP
  rule_action    = "allow"
  cidr_block     = var.nacl_allowed_cidr
  from_port      = 443
  to_port        = 443
}

# Note: The aws_network_acl resource includes implicit deny-all rules for
# both ingress and egress at rule number *, ensuring that any traffic
# not explicitly allowed by the rules above is blocked.
