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
  description = "The AWS region to deploy resources in."
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "The deployment environment name (e.g., dev, prod)."
  type        = string
  default     = "security-demo"
}

variable "common_tags" {
  description = "A map of common tags to apply to all resources."
  type        = map(string)
  default = {
    ManagedBy   = "Terraform"
    Environment = "security-demo"
  }
}

#------------------------------------------------------------------------------
# KMS Key for Encryption
# Security Control: Encryption at rest for supported services (e.g., CloudWatch Logs).
#------------------------------------------------------------------------------
resource "aws_kms_key" "log_encryption_key" {
  description             = "KMS key for encrypting CloudWatch log groups"
  enable_key_rotation     = true
  deletion_window_in_days = 7 # Use a value > 7 for production workloads.

  tags = var.common_tags
}

resource "aws_kms_alias" "log_encryption_key_alias" {
  name          = "alias/${var.environment}-log-key"
  target_key_id = aws_kms_key.log_encryption_key.key_id
}

#------------------------------------------------------------------------------
# VPC and Networking
# Security Control: Network segmentation and isolation.
#------------------------------------------------------------------------------
resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = merge(var.common_tags, {
    Name = "${var.environment}-main-vpc"
  })
}

#------------------------------------------------------------------------------
# VPC Flow Logging
# Security Control: Logging and monitoring of network traffic.
#------------------------------------------------------------------------------
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc/${var.environment}-flow-logs"
  retention_in_days = 90 # Set retention according to compliance requirements.
  kms_key_id        = aws_kms_key.log_encryption_key.arn

  tags = var.common_tags
}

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

data "aws_iam_policy_document" "flow_logs_policy" {
  statement {
    actions = [
      "logs:CreateLogGroup",
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogGroups",
      "logs:DescribeLogStreams"
    ]
    # Security Control: Least-privilege IAM policy without wildcards in resources.
    resources = [aws_cloudwatch_log_group.vpc_flow_logs.arn]
    effect    = "Allow"
  }
}

resource "aws_iam_policy" "flow_logs_policy" {
  name        = "${var.environment}-flow-logs-policy"
  description = "Allows VPC Flow Logs to publish to CloudWatch Logs"
  policy      = data.aws_iam_policy_document.flow_logs_policy.json
}

resource "aws_iam_role_policy_attachment" "flow_logs_attach" {
  role       = aws_iam_role.flow_logs_role.name
  policy_arn = aws_iam_policy.flow_logs_policy.arn
}

resource "aws_flow_log" "main_vpc_flow_log" {
  iam_role_arn    = aws_iam_role.flow_logs_role.arn
  log_destination = aws_cloudwatch_log_group.vpc_flow_logs.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.main.id

  # Security Control: Max aggregation interval provides more detailed logs.
  max_aggregation_interval = 60

  tags = merge(var.common_tags, {
    Name = "${var.environment}-main-vpc-flow-log"
  })

  depends_on = [aws_iam_role_policy_attachment.flow_logs_attach]
}

#------------------------------------------------------------------------------
# Network ACL
# Security Control: Stateless network firewall for subnets.
#------------------------------------------------------------------------------
resource "aws_network_acl" "main" {
  vpc_id = aws_vpc.main.id

  tags = merge(var.common_tags, {
    Name = "${var.environment}-main-nacl"
  })
}

#------------------------------------------------------------------------------
# Network ACL Rules
# Security Control: Least-privilege access control at the network layer.
# Explicitly defined rules prevent unintended access. No '0.0.0.0/0'.
#------------------------------------------------------------------------------

# Ingress Rule: Allow specific TCP traffic on port 80.
resource "aws_network_acl_rule" "allow_ingress_http" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "10.3.0.0/18"
  from_port      = 80
  to_port        = 80
}

# Ingress Rule: Allow return TCP traffic on ephemeral ports for stateful-like connections.
resource "aws_network_acl_rule" "allow_ingress_ephemeral" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 110
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "10.3.0.0/18"
  from_port      = 1024
  to_port        = 65535
}

# Egress Rule: Allow specific TCP traffic on port 443.
resource "aws_network_acl_rule" "allow_egress_https" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "10.3.0.0/18"
  from_port      = 443
  to_port        = 443
}

# Egress Rule: Allow return TCP traffic on ephemeral ports for stateful-like connections.
resource "aws_network_acl_rule" "allow_egress_ephemeral" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 110
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "10.3.0.0/18"
  from_port      = 1024
  to_port        = 65535
}
