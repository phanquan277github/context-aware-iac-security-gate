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
  description = "The deployment environment name (e.g., 'prod', 'dev')."
  type        = string
  default     = "security-demo"
}

variable "vpc_cidr_block" {
  description = "The CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "subnet_cidr_block" {
  description = "The CIDR block for the private subnet."
  type        = string
  default     = "10.0.1.0/24"
}

variable "common_tags" {
  description = "A map of tags to apply to all resources."
  type        = map(string)
  default = {
    Terraform   = "true"
    Environment = "security-demo"
  }
}

# KMS Key for encrypting CloudWatch logs
resource "aws_kms_key" "flow_logs_key" {
  description             = "KMS key for encrypting VPC Flow Logs"
  deletion_window_in_days = 10
  enable_key_rotation     = true # Security Best Practice: Enable key rotation
  tags                    = var.common_tags
}

# CloudWatch Log Group to store VPC Flow Logs
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc/${var.environment}-flow-logs"
  retention_in_days = 90                             # Security Best Practice: Retain logs for a defined period
  kms_key_id        = aws_kms_key.flow_logs_key.arn  # Security Best Practice: Encrypt logs at rest
  tags              = var.common_tags
}

# IAM Role allowing VPC Flow Logs to publish to CloudWatch
resource "aws_iam_role" "vpc_flow_logs_role" {
  name = "${var.environment}-vpc-flow-logs-role"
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
  tags = var.common_tags
}

# IAM Policy with least-privilege permissions for the flow logs role
resource "aws_iam_policy" "vpc_flow_logs_policy" {
  name        = "${var.environment}-vpc-flow-logs-policy"
  description = "Allows VPC Flow Logs to publish to CloudWatch Logs"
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
      }
    ]
  })
  tags = var.common_tags
}

# Attach the policy to the role, avoiding inline policies
resource "aws_iam_role_policy_attachment" "vpc_flow_logs_attach" {
  role       = aws_iam_role.vpc_flow_logs_role.name
  policy_arn = aws_iam_policy.vpc_flow_logs_policy.arn
}

# VPC resource
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr_block
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags                 = var.common_tags
}

# VPC Flow Log to capture all network traffic for security analysis
resource "aws_flow_log" "main" {
  log_destination      = aws_cloudwatch_log_group.vpc_flow_logs.arn
  log_destination_type = "cloud-watch-logs"
  iam_role_arn         = aws_iam_role.vpc_flow_logs_role.arn
  traffic_type         = "ALL" # Logging: Capture accepted and rejected traffic
  vpc_id               = aws_vpc.main.id
  tags                 = var.common_tags
}

# Private subnet to prevent direct public exposure of resources
resource "aws_subnet" "private" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.subnet_cidr_block
  map_public_ip_on_launch = false # No Public Exposure: Ensure instances are not publicly addressable
  tags = merge(var.common_tags, {
    Name = "${var.environment}-private-subnet"
  })
}

# Custom Network ACL for granular, stateless traffic control
resource "aws_network_acl" "main" {
  vpc_id     = aws_vpc.main.id
  subnet_ids = [aws_subnet.private.id]

  # Egress Rule: Allow outbound HTTPS traffic to the internet (e.g., for patching, API calls)
  egress {
    rule_number = 100
    protocol    = "tcp" # 6
    action      = "allow"
    cidr_block  = "0.0.0.0/0"
    from_port   = 443
    to_port     = 443
  }

  # Egress Rule: Deny all other outbound traffic by default
  egress {
    rule_number = 65535 # Last rule evaluated
    protocol    = "-1"  # All protocols
    action      = "deny"
    cidr_block  = "0.0.0.0/0"
    from_port   = 0
    to_port     = 0
  }

  # Ingress Rule: Allow return traffic for established outbound HTTPS connections
  ingress {
    rule_number = 100
    protocol    = "tcp" # 6
    action      = "allow"
    cidr_block  = "0.0.0.0/0"
    from_port   = 1024 # Ephemeral ports
    to_port     = 65535
  }

  # Ingress Rule: Deny all other inbound traffic from any source
  ingress {
    rule_number = 65535 # Last rule evaluated
    protocol    = "-1"  # All protocols
    action      = "deny"
    cidr_block  = "0.0.0.0/0"
    from_port   = 0
    to_port     = 0
  }

  tags = merge(var.common_tags, {
    Name = "${var.environment}-main-nacl"
  })
}
