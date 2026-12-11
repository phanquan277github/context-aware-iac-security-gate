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

# --- Variables ---

variable "aws_region" {
  description = "The AWS region to deploy resources in."
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "The name of the environment (e.g., 'prod', 'dev')."
  type        = string
  default     = "dev"
}

variable "vpc_cidr" {
  description = "The CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "public_subnet_cidrs" {
  description = "A list of CIDR blocks for the public subnets."
  type        = list(string)
  default     = ["10.0.1.0/24", "10.0.2.0/24"]
}

variable "private_subnet_cidrs" {
  description = "A list of CIDR blocks for the private subnets used by the database."
  type        = list(string)
  default     = ["10.0.101.0/24", "10.0.102.0/24"]
}

variable "trusted_source_cidr" {
  description = "The trusted source CIDR block for database access (e.g., your office network or bastion host). Must not be 0.0.0.0/0."
  type        = string
}

variable "common_tags" {
  description = "A map of tags to apply to all resources."
  type        = map(string)
  default = {
    ManagedBy = "Terraform"
  }
}

# --- Data Sources ---

data "aws_availability_zones" "available" {
  state = "available"
}

# --- VPC and Networking ---

resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-vpc"
    }
  )
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-igw"
    }
  )
}

# --- Public Subnets and Routing ---

resource "aws_subnet" "public" {
  count                   = 2
  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.public_subnet_cidrs[count.index]
  availability_zone       = data.aws_availability_zones.available.names[count.index]
  map_public_ip_on_launch = true # Typically for bastion hosts or LBs, not application servers

  tags = merge(
    var.common_tags,
    {
      Name   = "${var.environment}-public-subnet-${count.index + 1}"
      Tier   = "Public"
      AZ-idx = count.index
    }
  )
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  # Security: Route to IGW for controlled internet access
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-public-rt"
    }
  )
}

resource "aws_route_table_association" "public" {
  count          = length(aws_subnet.public)
  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}

# --- Private Subnets for Databases and Routing ---

resource "aws_subnet" "private" {
  count             = 2
  vpc_id            = aws_vpc.main.id
  cidr_block        = var.private_subnet_cidrs[count.index]
  availability_zone = data.aws_availability_zones.available.names[count.index]

  tags = merge(
    var.common_tags,
    {
      Name   = "${var.environment}-private-subnet-${count.index + 1}"
      Tier   = "Private"
      AZ-idx = count.index
    }
  )
}

resource "aws_db_subnet_group" "default" {
  name       = "${var.environment}-db-subnet-group"
  # Security: Use private subnets to prevent direct public access to databases
  subnet_ids = [for s in aws_subnet.private : s.id]

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-db-subnet-group"
    }
  )
}

# --- Database Security Group ---

resource "aws_security_group" "database_sg" {
  name        = "${var.environment}-database-sg"
  description = "Security group for database access"
  vpc_id      = aws_vpc.main.id

  # Security: Ingress is restricted to a trusted CIDR block.
  # Avoid 0.0.0.0/0 to prevent public exposure of the database ports.
  ingress {
    description = "PostgreSQL from trusted network"
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    cidr_blocks = [var.trusted_source_cidr]
  }

  ingress {
    description = "MySQL from trusted network"
    from_port   = 3306
    to_port     = 3306
    protocol    = "tcp"
    cidr_blocks = [var.trusted_source_cidr]
  }

  # Security: Egress is restricted to anywhere for patching/updates via NAT.
  # For higher security, restrict this to specific endpoints.
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-database-sg"
    }
  )
}

# --- Logging and Monitoring ---

resource "aws_kms_key" "flow_logs_key" {
  description             = "KMS key for encrypting VPC Flow Logs in CloudWatch"
  deletion_window_in_days = 7
  enable_key_rotation     = true

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-flow-logs-key"
    }
  )
}

resource "aws_cloudwatch_log_group" "flow_logs" {
  name              = "/aws/vpc-flow-logs/${var.environment}"
  retention_in_days = 90
  # Security: Encrypt log data at rest
  kms_key_id = aws_kms_key.flow_logs_key.arn

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-vpc-flow-logs"
    }
  )
}

resource "aws_iam_role" "flow_logs_role" {
  name = "${var.environment}-flow-logs-role"

  # Security: Least-privilege trust policy for the VPC Flow Logs service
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
}

resource "aws_iam_policy" "flow_logs_policy" {
  name   = "${var.environment}-flow-logs-policy"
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
        # Security: Least-privilege IAM policy without wildcards in resources
        Resource = aws_cloudwatch_log_group.flow_logs.arn
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "flow_logs_attachment" {
  role       = aws_iam_role.flow_logs_role.name
  policy_arn = aws_iam_policy.flow_logs_policy.arn
}

resource "aws_flow_log" "main" {
  # Security: Enable VPC Flow Logs for network traffic visibility and threat detection
  log_destination_type = "cloud-watch-logs"
  log_destination      = aws_cloudwatch_log_group.flow_logs.arn
  iam_role_arn         = aws_iam_role.flow_logs_role.arn
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id
  # Security: Encrypt logs in transit to CloudWatch
  destination_options {
    file_format                = "plain-text"
    per_hour_partition         = true
    transit_encryption_enabled = true
  }

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-vpc-flow-log"
    }
  )

  depends_on = [aws_iam_role_policy_attachment.flow_logs_attachment]
}
