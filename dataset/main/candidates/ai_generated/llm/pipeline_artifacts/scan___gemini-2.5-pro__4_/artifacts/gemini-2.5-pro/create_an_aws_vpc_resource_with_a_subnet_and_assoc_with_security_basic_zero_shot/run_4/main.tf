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
  region = "us-east-1" # Specify your desired AWS region
}

# Use a data source to get available AZs in the current region
# This avoids hardcoding AZs and makes the configuration more portable
data "aws_availability_zones" "available" {
  state = "available"
}

# Standard tags to apply to all resources for identification and cost management
locals {
  standard_tags = {
    Environment = "production"
    ManagedBy   = "Terraform"
    Project     = "SecureVPC"
  }
}

# KMS Key for encrypting VPC Flow Logs in CloudWatch
resource "aws_kms_key" "flow_logs_key" {
  description             = "KMS key for encrypting VPC Flow Logs"
  deletion_window_in_days = 10
  enable_key_rotation     = true
  tags                    = local.standard_tags
}

resource "aws_kms_alias" "flow_logs_key_alias" {
  name          = "alias/vpc-flow-logs"
  target_key_id = aws_kms_key.flow_logs_key.key_id
}

# CloudWatch Log Group for storing VPC Flow Logs
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc/secure-flow-logs"
  retention_in_days = 90 # Set a retention policy for logs
  kms_key_id        = aws_kms_key.flow_logs_key.arn
  tags              = local.standard_tags
}

# IAM Role and Policy allowing the VPC Flow Logs service to publish to CloudWatch
resource "aws_iam_role" "vpc_flow_logs_role" {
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
  tags = local.standard_tags
}

resource "aws_iam_role_policy" "vpc_flow_logs_policy" {
  name = "vpc-flow-logs-policy"
  role = aws_iam_role.vpc_flow_logs_role.id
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

# A secure VPC with a private CIDR range
resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(local.standard_tags, {
    Name = "secure-main-vpc"
  })
}

# VPC Flow Logs to capture all IP traffic for monitoring and security analysis
resource "aws_flow_log" "main_vpc_flow_logs" {
  # Security Control: Enable logging for all traffic (accepted and rejected)
  log_destination      = aws_cloudwatch_log_group.vpc_flow_logs.arn
  log_destination_type = "cloud-watch-logs"
  iam_role_arn         = aws_iam_role.vpc_flow_logs_role.arn
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id
  tags                 = local.standard_tags
}

# A private subnet within the VPC. No public IPs will be assigned.
resource "aws_subnet" "private" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.1.0/24"
  availability_zone = data.aws_availability_zones.available.names[0]

  # Security Control: Ensure instances in this subnet do not get public IPs by default
  map_public_ip_on_launch = false

  tags = merge(local.standard_tags, {
    Name = "secure-private-subnet-a"
  })
}

# Custom Network ACL to control traffic at the subnet level
resource "aws_network_acl" "main" {
  vpc_id     = aws_vpc.main.id
  subnet_ids = [aws_subnet.private.id]

  tags = merge(local.standard_tags, {
    Name = "secure-main-nacl"
  })
}

# --- INGRESS RULES ---
# Security Control: Least-privilege NACL rules. NACLs are stateless, so return traffic must be explicitly allowed.

# Allow inbound HTTPS traffic from any source
resource "aws_network_acl_rule" "allow_inbound_https" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  egress         = false
  protocol       = "tcp" # TCP protocol
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 443
  to_port        = 443
}

# Allow inbound traffic on ephemeral ports for return connections
resource "aws_network_acl_rule" "allow_inbound_ephemeral" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 110
  egress         = false
  protocol       = "tcp" # TCP protocol
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 1024
  to_port        = 65535
}

# --- EGRESS RULES ---
# Security Control: Explicitly define allowed outbound traffic.

# Allow outbound HTTPS traffic to any destination
resource "aws_network_acl_rule" "allow_outbound_https" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  egress         = true
  protocol       = "tcp" # TCP protocol
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 443
  to_port        = 443
}

# Allow outbound traffic on ephemeral ports for return connections
resource "aws_network_acl_rule" "allow_outbound_ephemeral" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 110
  egress         = true
  protocol       = "tcp" # TCP protocol
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 1024
  to_port        = 65535
}

# Note: The default VPC NACL allows all traffic. This custom NACL replaces that.
# Terraform does not create an explicit "deny all" rule because any traffic that does
# not match a rule is implicitly denied by the default NACL behavior.
