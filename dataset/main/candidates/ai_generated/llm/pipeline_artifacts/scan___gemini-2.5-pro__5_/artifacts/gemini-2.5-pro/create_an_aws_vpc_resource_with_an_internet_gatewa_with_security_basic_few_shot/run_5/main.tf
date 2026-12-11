# Provider configuration for AWS
provider "aws" {
  region = var.aws_region
}

# Variables for customizable values
variable "aws_region" {
  description = "The AWS region to deploy resources in."
  type        = string
  default     = "us-east-1"
}

variable "vpc_cidr_block" {
  description = "The CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "public_subnet_cidr_block" {
  description = "The CIDR block for the public subnet."
  type        = string
  default     = "10.0.1.0/24"
}

variable "destination_cidr_block" {
  description = "The destination CIDR block for the internet-bound route."
  type        = string
  default     = "0.0.0.0/0"
}

variable "environment" {
  description = "The environment name (e.g., 'prod', 'dev')."
  type        = string
  default     = "dev"
}

# --- VPC and Networking Resources ---

# Creates the Virtual Private Cloud (VPC)
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr_block
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name        = "${var.environment}-vpc"
    Environment = var.environment
  }
}

# Creates an Internet Gateway to allow communication with the internet
resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name        = "${var.environment}-igw"
    Environment = var.environment
  }
}

# Creates a public subnet. Resources in this subnet can be publicly accessible
# when associated with the public route table.
resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.public_subnet_cidr_block
  map_public_ip_on_launch = true # Instances launched here get a public IP

  tags = {
    Name        = "${var.environment}-public-subnet"
    Environment = var.environment
    Tier        = "Public"
  }
}

# Creates a custom route table for public subnets
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name        = "${var.environment}-public-rt"
    Environment = var.environment
  }
}

# Creates a route in the public route table to direct internet-bound traffic to the IGW
resource "aws_route" "public_internet_access" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = var.destination_cidr_block
  gateway_id             = aws_internet_gateway.main.id

  # This depends on the IGW being attached to the VPC
  depends_on = [aws_internet_gateway.main]
}

# Associates the public subnet with the public route table
resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

# --- Security and Logging Resources ---

# KMS Key for encrypting CloudWatch Logs
resource "aws_kms_key" "flow_logs_key" {
  description             = "KMS key for encrypting VPC Flow Logs"
  enable_key_rotation     = true
  deletion_window_in_days = 7

  tags = {
    Name        = "${var.environment}-flow-logs-kms-key"
    Environment = var.environment
  }
}

# CloudWatch Log Group to store VPC Flow Logs
resource "aws_cloudwatch_log_group" "flow_logs" {
  name              = "/aws/vpc-flow-logs/${var.environment}"
  retention_in_days = 90 # Set log retention policy
  kms_key_id        = aws_kms_key.flow_logs_key.arn

  tags = {
    Name        = "${var.environment}-flow-logs-group"
    Environment = var.environment
  }
}

# IAM Role for VPC Flow Logs service
resource "aws_iam_role" "flow_logs_role" {
  name = "${var.environment}-flow-logs-role"

  # Trust policy allowing the Flow Logs service to assume this role
  assume_role_policy = jsonencode({
    Version = "2.0"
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
    Name        = "${var.environment}-flow-logs-role"
    Environment = var.environment
  }
}

# IAM Policy with least-privilege permissions for Flow Logs
resource "aws_iam_policy" "flow_logs_policy" {
  name        = "${var.environment}-flow-logs-policy"
  description = "IAM policy for VPC Flow Logs to write to CloudWatch"

  policy = jsonencode({
    Version = "2.0"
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
        Resource = "${aws_cloudwatch_log_group.flow_logs.arn}:*"
      }
    ]
  })
}

# Attaches the policy to the role, following best practice of not using inline policies
resource "aws_iam_role_policy_attachment" "flow_logs_attach" {
  role       = aws_iam_role.flow_logs_role.name
  policy_arn = aws_iam_policy.flow_logs_policy.arn
}

# Security Control: Enable VPC Flow Logs for traffic monitoring and analysis
resource "aws_flow_log" "main" {
  iam_role_arn         = aws_iam_role.flow_logs_role.arn
  log_destination      = aws_cloudwatch_log_group.flow_logs.arn
  log_destination_type = "cloud-watch-logs"
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id

  # Ensure role and log group are created before the flow log
  depends_on = [
    aws_iam_role_policy_attachment.flow_logs_attach,
    aws_cloudwatch_log_group.flow_logs
  ]

  tags = {
    Name        = "${var.environment}-vpc-flow-log"
    Environment = var.environment
  }
}
