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

variable "vpc_cidr_block" {
  description = "The IPv4 CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "subnet_cidr_block" {
  description = "The IPv4 CIDR block for the private subnet."
  type        = string
  default     = "10.0.1.0/24"
}

variable "environment" {
  description = "The environment name to use for resource tagging."
  type        = string
  default     = "secure-prod"
}

variable "common_tags" {
  description = "A map of tags to assign to all resources."
  type        = map(string)
  default = {
    ManagedBy = "Terraform"
  }
}

# --- VPC and Networking ---

resource "aws_vpc" "main" {
  cidr_block                       = var.vpc_cidr_block
  enable_dns_support               = true
  enable_dns_hostnames             = true
  assign_generated_ipv6_cidr_block = true # Required for Egress-Only Internet Gateway

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-main-vpc"
    }
  )
}

resource "aws_subnet" "private_ipv6" {
  vpc_id                              = aws_vpc.main.id
  cidr_block                          = var.subnet_cidr_block
  assign_ipv6_address_on_creation     = true
  ipv6_cidr_block                     = cidrsubnet(aws_vpc.main.ipv6_cidr_block, 8, 1)
  map_public_ip_on_launch             = false # Security Control: No public IPs for instances in this subnet
  private_dns_hostname_type_on_launch = "ip-name"

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-private-subnet"
    }
  )
}

resource "aws_egress_only_internet_gateway" "eoiw" {
  vpc_id = aws_vpc.main.id

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-eoiw"
    }
  )
}

resource "aws_route_table" "private_rt" {
  vpc_id = aws_vpc.main.id

  # Security Control: Route for IPv6 egress traffic only, no IPv4 internet access.
  route {
    destination_ipv6_cidr_block = "::/0"
    egress_only_gateway_id      = aws_egress_only_internet_gateway.eoiw.id
  }

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-private-rt"
    }
  )
}

resource "aws_route_table_association" "private" {
  subnet_id      = aws_subnet.private_ipv6.id
  route_table_id = aws_route_table.private_rt.id
}

# --- Logging and Monitoring ---

# Security Control: KMS key to encrypt CloudWatch logs at rest.
resource "aws_kms_key" "flow_logs_key" {
  description             = "KMS key for encrypting VPC flow logs"
  deletion_window_in_days = 7
  enable_key_rotation     = true

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-flow-logs-key"
    }
  )
}

# Security Control: CloudWatch Log Group for capturing all VPC traffic logs.
resource "aws_cloudwatch_log_group" "flow_logs" {
  name              = "/aws/vpc/${var.environment}-flow-logs"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.flow_logs_key.arn

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-flow-logs"
    }
  )
}

# Security Control: Least-privilege IAM Role for the VPC Flow Logs service.
resource "aws_iam_role" "flow_logs_role" {
  name = "${var.environment}-flow-logs-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Action = "sts:AssumeRole",
        Effect = "Allow",
        Principal = {
          Service = "vpc-flow-logs.amazonaws.com"
        }
      }
    ]
  })

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-flow-logs-role"
    }
  )
}

# Security Control: Least-privilege IAM policy attached to the role, not inline.
resource "aws_iam_role_policy" "flow_logs_policy" {
  name = "${var.environment}-flow-logs-policy"
  role = aws_iam_role.flow_logs_role.id

  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogStreams"
        ],
        Effect   = "Allow",
        Resource = "${aws_cloudwatch_log_group.flow_logs.arn}:*"
      }
    ]
  })
}

# Security Control: Enable VPC Flow Logs for all traffic (accepted and rejected).
resource "aws_flow_log" "main" {
  iam_role_arn         = aws_iam_role.flow_logs_role.arn
  log_destination_type = "cloud-watch-logs"
  log_group_name       = aws_cloudwatch_log_group.flow_logs.name
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id
  max_aggregation_interval = 60

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-vpc-flow-log"
    }
  )
}
