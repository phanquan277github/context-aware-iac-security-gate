# Terraform configuration with required providers
terraform {
  required_version = ">= 1.0.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0.0"
    }
  }
}

# AWS Provider configuration
provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Environment = var.environment
      ManagedBy   = "terraform"
      Project     = var.project_name
    }
  }
}

# Variables
variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "production"
}

variable "project_name" {
  description = "Project name for tagging"
  type        = string
  default     = "secure-vpc"
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "ipv6_cidr_block" {
  description = "IPv6 CIDR block for the VPC (assigned by AWS)"
  type        = bool
  default     = true
}

# VPC with IPv6 support (Egress-Only IGW requires IPv6)
# Security: DNS hostnames and support enabled for private DNS resolution
resource "aws_vpc" "main" {
  cidr_block = var.vpc_cidr

  # Egress-Only Internet Gateway requires IPv6
  assign_generated_ipv6_cidr_block = var.ipv6_cidr_block

  # Enable DNS support for VPC endpoints and private DNS
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name = "${var.project_name}-vpc"
  }
}

# Egress-Only Internet Gateway
# Security: Allows outbound IPv6 traffic only, no inbound connections from internet
# This is more secure than a regular Internet Gateway as it prevents unsolicited inbound traffic
resource "aws_egress_only_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${var.project_name}-eigw"
  }
}

# Private subnet for IPv6 workloads with egress-only access
resource "aws_subnet" "private_ipv6" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = cidrsubnet(var.vpc_cidr, 8, 1)
  ipv6_cidr_block   = cidrsubnet(aws_vpc.main.ipv6_cidr_block, 8, 1)
  availability_zone = "${var.aws_region}a"

  # Security: Do not assign public IPs by default
  map_public_ip_on_launch = false

  # Assign IPv6 addresses on launch for egress-only connectivity
  assign_ipv6_address_on_creation = true

  tags = {
    Name = "${var.project_name}-private-subnet-ipv6"
    Type = "private"
  }
}

# Route table for private subnet with egress-only access
resource "aws_route_table" "private_ipv6" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${var.project_name}-private-rt-ipv6"
  }
}

# Route for IPv6 egress-only traffic
# Security: Only allows outbound IPv6 traffic, inbound connections are blocked
resource "aws_route" "ipv6_egress" {
  route_table_id              = aws_route_table.private_ipv6.id
  destination_ipv6_cidr_block = "::/0"
  egress_only_gateway_id      = aws_egress_only_internet_gateway.main.id
}

# Associate route table with private subnet
resource "aws_route_table_association" "private_ipv6" {
  subnet_id      = aws_subnet.private_ipv6.id
  route_table_id = aws_route_table.private_ipv6.id
}

# VPC Flow Logs for security monitoring
# Security: Captures all network traffic for audit and security analysis
resource "aws_flow_log" "main" {
  vpc_id                   = aws_vpc.main.id
  traffic_type             = "ALL"
  log_destination_type     = "cloud-watch-logs"
  log_destination          = aws_cloudwatch_log_group.flow_logs.arn
  iam_role_arn             = aws_iam_role.flow_logs.arn
  max_aggregation_interval = 60

  tags = {
    Name = "${var.project_name}-flow-logs"
  }
}

# CloudWatch Log Group for VPC Flow Logs
# Security: Encrypted with KMS and retention policy configured
resource "aws_cloudwatch_log_group" "flow_logs" {
  name              = "/aws/vpc-flow-logs/${var.project_name}"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.flow_logs.arn

  tags = {
    Name = "${var.project_name}-flow-logs"
  }
}

# KMS key for encrypting VPC Flow Logs
# Security: Customer-managed key with rotation enabled
resource "aws_kms_key" "flow_logs" {
  description             = "KMS key for VPC Flow Logs encryption"
  deletion_window_in_days = 30
  enable_key_rotation     = true

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "Enable IAM User Permissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      },
      {
        Sid    = "Allow CloudWatch Logs"
        Effect = "Allow"
        Principal = {
          Service = "logs.${var.aws_region}.amazonaws.com"
        }
        Action = [
          "kms:Encrypt*",
          "kms:Decrypt*",
          "kms:ReEncrypt*",
          "kms:GenerateDataKey*",
          "kms:Describe*"
        ]
        Resource = "*"
        Condition = {
          ArnEquals = {
            "kms:EncryptionContext:aws:logs:arn" = "arn:aws:logs:${var.aws_region}:${data.aws_caller_identity.current.account_id}:log-group:/aws/vpc-flow-logs/${var.project_name}"
          }
        }
      }
    ]
  })

  tags = {
    Name = "${var.project_name}-flow-logs-key"
  }
}

resource "aws_kms_alias" "flow_logs" {
  name          = "alias/${var.project_name}-flow-logs"
  target_key_id = aws_kms_key.flow_logs.key_id
}

# IAM role for VPC Flow Logs
resource "aws_iam_role" "flow_logs" {
  name = "${var.project_name}-flow-logs-role"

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

  tags = {
    Name = "${var.project_name}-flow-logs-role"
  }
}

# IAM policy for VPC Flow Logs
# Security: Least privilege - only allows writing to specific log group
resource "aws_iam_role_policy" "flow_logs" {
  name = "${var.project_name}-flow-logs-policy"
  role = aws_iam_role.flow_logs.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogGroups",
          "logs:DescribeLogStreams"
        ]
        Resource = "${aws_cloudwatch_log_group.flow_logs.arn}:*"
      }
    ]
  })
}

# Default security group - restrict all traffic
# Security: Default security group should deny all traffic
resource "aws_default_security_group" "default" {
  vpc_id = aws_vpc.main.id

  # No ingress or egress rules - denies all traffic by default
  tags = {
    Name = "${var.project_name}-default-sg-restricted"
  }
}

# Data source for current AWS account
data "aws_caller_identity" "current" {}

# Outputs
output "vpc_id" {
  description = "The ID of the VPC"
  value       = aws_vpc.main.id
}

output "vpc_cidr_block" {
  description = "The CIDR block of the VPC"
  value       = aws_vpc.main.cidr_block
}

output "vpc_ipv6_cidr_block" {
  description = "The IPv6 CIDR block of the VPC"
  value       = aws_vpc.main.ipv6_cidr_block
}

output "egress_only_internet_gateway_id" {
  description = "The ID of the Egress-Only Internet Gateway"
  value       = aws_egress_only_internet_gateway.main.id
}

output "private_subnet_id" {
  description = "The ID of the private IPv6 subnet"
  value       = aws_subnet.private_ipv6.id
}

output "flow_logs_log_group_arn" {
  description = "The ARN of the CloudWatch Log Group for VPC Flow Logs"
  value       = aws_cloudwatch_log_group.flow_logs.arn
}
