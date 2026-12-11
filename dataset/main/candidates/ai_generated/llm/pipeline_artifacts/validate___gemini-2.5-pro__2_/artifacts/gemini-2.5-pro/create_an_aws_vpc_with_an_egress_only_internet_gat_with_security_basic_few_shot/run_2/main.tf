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
  description = "The deployment environment name (e.g., 'prod', 'dev')."
  type        = string
  default     = "dev"
}

variable "vpc_cidr_block" {
  description = "The IPv4 CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "private_subnet_ipv4_cidr_block" {
  description = "The IPv4 CIDR block for the private subnet."
  type        = string
  default     = "10.0.1.0/24"
}

variable "common_tags" {
  description = "A map of tags to apply to all resources."
  type        = map(string)
  default = {
    ManagedBy   = "Terraform"
    Environment = "dev"
  }
}

# KMS key for encrypting CloudWatch logs
resource "aws_kms_key" "flow_logs_key" {
  description             = "KMS key for encrypting VPC flow logs"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  tags                    = var.common_tags
}

# CloudWatch Log Group to store VPC Flow Logs, encrypted with our KMS key
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc-flow-logs/${var.environment}-vpc"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.flow_logs_key.arn
  tags              = var.common_tags
}

# IAM Role for VPC Flow Logs service to publish logs to CloudWatch
resource "aws_iam_role" "vpc_flow_logs" {
  name               = "${var.environment}-vpc-flow-logs-role"
  assume_role_policy = jsonencode({
    Version   = "2012-10-17",
    Statement = [
      {
        Effect    = "Allow",
        Principal = {
          Service = "vpc-flow-logs.amazonaws.com"
        },
        Action = "sts:AssumeRole"
      }
    ]
  })
  tags = var.common_tags
}

# Least-privilege IAM policy for the VPC Flow Logs role
resource "aws_iam_policy" "vpc_flow_logs" {
  name        = "${var.environment}-vpc-flow-logs-policy"
  description = "Allows VPC Flow Logs to publish to a specific CloudWatch Log Group"
  policy      = jsonencode({
    Version   = "2012-10-17",
    Statement = [
      {
        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogGroups"
        ],
        Effect   = "Allow",
        # Security: Resource is scoped to the specific log group, not a wildcard
        Resource = aws_cloudwatch_log_group.vpc_flow_logs.arn
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "vpc_flow_logs" {
  role       = aws_iam_role.vpc_flow_logs.name
  policy_arn = aws_iam_policy.vpc_flow_logs.arn
}

# VPC with both IPv4 and IPv6 CIDR blocks enabled
resource "aws_vpc" "main" {
  cidr_block                           = var.vpc_cidr_block
  assign_generated_ipv6_cidr_block     = true
  enable_dns_support                   = true
  enable_dns_hostnames                 = true
  instance_tenancy                     = "default"

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-vpc"
    }
  )
}

# Security: Enables comprehensive VPC traffic logging
resource "aws_flow_log" "main_vpc" {
  iam_role_arn         = aws_iam_role.vpc_flow_logs.arn
  log_destination      = aws_cloudwatch_log_group.vpc_flow_logs.arn
  log_destination_type = "cloud-watch-logs"
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id

  # Security: Encrypt logs in transit using TLS
  destination_options {
    file_format                = "plain-text"
    per_hour_partition         = true
    transit_encryption_enabled = true
  }

  tags = var.common_tags
}

# Egress-Only Internet Gateway to allow IPv6 outbound traffic while blocking inbound
resource "aws_egress_only_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-eoigw"
    }
  )
}

# Private subnet for resources that need outbound-only internet access
resource "aws_subnet" "private" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.private_subnet_ipv4_cidr_block
  availability_zone       = "${var.aws_region}a"
  assign_ipv6_address_on_creation = true
  ipv6_cidr_block         = cidrsubnet(aws_vpc.main.ipv6_cidr_block, 8, 1)

  # Security: No public IP addresses assigned in private subnets
  map_public_ip_on_launch = false

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-private-subnet-a"
    }
  )
}

# Route table for the private subnet
resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-private-rt"
    }
  )
}

# Route for IPv6 egress traffic via the Egress-Only Internet Gateway
resource "aws_route" "private_ipv6_egress" {
  route_table_id              = aws_route_table.private.id
  destination_ipv6_cidr_block = "::/0"
  egress_only_gateway_id      = aws_egress_only_internet_gateway.main.id
}

# Associate the private route table with the private subnet
resource "aws_route_table_association" "private" {
  subnet_id      = aws_subnet.private.id
  route_table_id = aws_route_table.private.id
}
