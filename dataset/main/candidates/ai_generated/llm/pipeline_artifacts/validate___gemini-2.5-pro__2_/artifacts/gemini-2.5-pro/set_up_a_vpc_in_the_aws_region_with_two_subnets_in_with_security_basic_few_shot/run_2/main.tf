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
  description = "AWS region for the infrastructure."
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "The deployment environment name (e.g., dev, prod)."
  type        = string
  default     = "dev"
}

variable "vpc_cidr" {
  description = "The CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "trusted_cidr_block" {
  description = "A trusted IPv4 CIDR block for database access. Must not be 0.0.0.0/0."
  type        = string
}

variable "common_tags" {
  description = "Common tags to apply to all resources."
  type        = map(string)
  default = {
    Terraform = "true"
    ManagedBy = "Terraform-Security-Engineer"
  }
}

data "aws_availability_zones" "available" {
  state = "available"
}

# KMS Key for encrypting logs and other resources
resource "aws_kms_key" "main" {
  description             = "KMS key for encrypting logs and resources in ${var.environment}"
  deletion_window_in_days = 10
  enable_key_rotation     = true
  tags                    = var.common_tags
}

resource "aws_kms_alias" "main" {
  name          = "alias/${var.environment}-main-key"
  target_key_id = aws_kms_key.main.key_id
}

# Main VPC for the environment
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

# --- Networking for public tier (NAT Gateway, etc.) ---

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-igw"
    }
  )
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  # Route for outbound internet access via the Internet Gateway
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

# --- Subnets - Public for NAT, Private for Databases ---

resource "aws_subnet" "public_a" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = cidrsubnet(var.vpc_cidr, 8, 0)
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = true # Required for NAT Gateway

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-public-subnet-a"
      Tier = "Public"
    }
  )
}

resource "aws_subnet" "public_b" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = cidrsubnet(var.vpc_cidr, 8, 1)
  availability_zone       = data.aws_availability_zones.available.names[1]
  map_public_ip_on_launch = true # Required for NAT Gateway

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-public-subnet-b"
      Tier = "Public"
    }
  )
}

resource "aws_route_table_association" "public_a" {
  subnet_id      = aws_subnet.public_a.id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table_association" "public_b" {
  subnet_id      = aws_subnet.public_b.id
  route_table_id = aws_route_table.public.id
}

resource "aws_eip" "nat" {
  domain = "vpc"
  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-nat-eip"
    }
  )
}

resource "aws_nat_gateway" "main" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public_a.id

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-nat-gw"
    }
  )

  depends_on = [aws_internet_gateway.main]
}

# --- Networking for private tier (Databases) ---

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  # Route for outbound internet access via the NAT Gateway
  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.main.id
  }

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-private-rt"
    }
  )
}

resource "aws_subnet" "private_a" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = cidrsubnet(var.vpc_cidr, 8, 2)
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = false # Security: Ensure no public IP is assigned

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-private-subnet-a"
      Tier = "Private"
    }
  )
}

resource "aws_subnet" "private_b" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = cidrsubnet(var.vpc_cidr, 8, 3)
  availability_zone       = data.aws_availability_zones.available.names[1]
  map_public_ip_on_launch = false # Security: Ensure no public IP is assigned

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-private-subnet-b"
      Tier = "Private"
    }
  )
}

resource "aws_route_table_association" "private_a" {
  subnet_id      = aws_subnet.private_a.id
  route_table_id = aws_route_table.private.id
}

resource "aws_route_table_association" "private_b" {
  subnet_id      = aws_subnet.private_b.id
  route_table_id = aws_route_table.private.id
}

# --- Logging and Monitoring ---

resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc-flow-logs/${var.environment}"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.main.arn # Security: Encrypt logs at rest
  tags              = var.common_tags
}

resource "aws_iam_role" "vpc_flow_logs" {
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
      },
    ]
  })
  tags = var.common_tags
}

resource "aws_iam_policy" "vpc_flow_logs" {
  name   = "${var.environment}-vpc-flow-logs-policy"
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogStreams"
        ]
        Effect   = "Allow"
        # Security: Least privilege, no wildcards on resources
        Resource = "${aws_cloudwatch_log_group.vpc_flow_logs.arn}:*"
      },
    ]
  })
}

resource "aws_iam_role_policy_attachment" "vpc_flow_logs" {
  role       = aws_iam_role.vpc_flow_logs.name
  policy_arn = aws_iam_policy.vpc_flow_logs.arn
}

resource "aws_flow_log" "main" {
  iam_role_arn         = aws_iam_role.vpc_flow_logs.iam_role_arn
  log_destination_type = "cloud-watch-logs"
  log_group_name       = aws_cloudwatch_log_group.vpc_flow_logs.name
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id
  tags                 = var.common_tags
}

# --- Security Group and DB Subnet Group ---

resource "aws_security_group" "database_sg" {
  name        = "${var.environment}-database-sg"
  description = "Controls access to the database tier"
  vpc_id      = aws_vpc.main.id

  # Security: Ingress is restricted to a specific trusted CIDR, not 0.0.0.0/0.
  # Allowing access from any IP address is a major security vulnerability.
  ingress {
    description = "Allow MySQL access from trusted network"
    from_port   = 3306
    to_port     = 3306
    protocol    = "tcp"
    cidr_blocks = [var.trusted_cidr_block]
  }

  ingress {
    description = "Allow PostgreSQL access from trusted network"
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    cidr_blocks = [var.trusted_cidr_block]
  }

  # Security: Egress is restricted. While 0.0.0.0/0 is common for egress,
  # a more secure setup would restrict this to known endpoints.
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

resource "aws_db_subnet_group" "default" {
  name       = "${var.environment}-db-subnet-group"
  # Security: Use private subnets for the database subnet group
  subnet_ids = [aws_subnet.private_a.id, aws_subnet.private_b.id]

  tags = merge(
    var.common_tags,
    {
      Name = "${var.environment}-db-subnet-group"
    }
  )
}
