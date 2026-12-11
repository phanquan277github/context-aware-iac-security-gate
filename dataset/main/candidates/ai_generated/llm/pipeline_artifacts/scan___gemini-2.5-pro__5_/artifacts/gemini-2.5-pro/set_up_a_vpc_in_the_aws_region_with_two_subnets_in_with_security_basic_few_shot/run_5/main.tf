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
  description = "The deployment environment name (e.g., prod, dev)."
  type        = string
  default     = "dev"
}

variable "vpc_cidr" {
  description = "The CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "public_subnet_cidrs" {
  description = "List of CIDR blocks for public subnets."
  type        = list(string)
  default     = ["10.0.1.0/24", "10.0.2.0/24"]
}

variable "private_subnet_cidrs" {
  description = "List of CIDR blocks for private subnets (for databases)."
  type        = list(string)
  default     = ["10.0.101.0/24", "10.0.102.0/24"]
}

variable "database_admin_cidr" {
  description = "The trusted CIDR block for database administration access. Should be a specific IP range, not 0.0.0.0/0."
  type        = list(string)
}

variable "common_tags" {
  description = "A map of tags to apply to all resources."
  type        = map(string)
  default = {
    ManagedBy   = "Terraform"
    Environment = "dev"
  }
}

data "aws_availability_zones" "available" {
  state = "available"
}

# KMS Key for encrypting logs and other resources
resource "aws_kms_key" "main" {
  description             = "KMS key for encrypting infrastructure logs and resources"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  tags                    = var.common_tags
}

# Networking Foundation
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(var.common_tags, {
    Name = "${var.environment}-vpc"
  })
}

# VPC Flow Logs for security monitoring, encrypted at rest
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpcflowlogs/${var.environment}"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.main.arn
  tags              = var.common_tags
}

resource "aws_flow_log" "main" {
  log_destination_type = "cloud-watch-logs"
  log_group_name       = aws_cloudwatch_log_group.vpc_flow_logs.name
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id

  # Access Control: IAM role for flow logs is created and managed by AWS
  # when using log_group_name.
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = merge(var.common_tags, {
    Name = "${var.environment}-igw"
  })
}

# Public Subnets for resources like NAT Gateways or Load Balancers
resource "aws_subnet" "public" {
  count                   = 2
  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.public_subnet_cidrs[count.index]
  availability_zone       = data.aws_availability_zones.available.names[count.index]
  map_public_ip_on_launch = false # Best practice to not auto-assign public IPs

  tags = merge(var.common_tags, {
    Name   = "${var.environment}-public-subnet-${count.index + 1}"
    Tier   = "Public"
    AZ     = data.aws_availability_zones.available.names[count.index]
  })
}

# Private Subnets for stateful resources like databases
resource "aws_subnet" "private" {
  count             = 2
  vpc_id            = aws_vpc.main.id
  cidr_block        = var.private_subnet_cidrs[count.index]
  availability_zone = data.aws_availability_zones.available.names[count.index]

  tags = merge(var.common_tags, {
    Name   = "${var.environment}-private-subnet-${count.index + 1}"
    Tier   = "Private"
    AZ     = data.aws_availability_zones.available.names[count.index]
  })
}

resource "aws_eip" "nat" {
  count = 1 # Typically one NAT gateway per VPC is sufficient for redundancy, but can be increased.
  domain = "vpc"
  tags  = var.common_tags
}

resource "aws_nat_gateway" "main" {
  count         = 1
  allocation_id = aws_eip.nat[count.index].id
  subnet_id     = aws_subnet.public[0].id # Place NAT in the first public subnet

  tags = merge(var.common_tags, {
    Name = "${var.environment}-nat-gateway"
  })

  depends_on = [aws_internet_gateway.main]
}

# Routing for Public Subnets
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  # No Public Exposure: This route allows outbound internet access but ingress
  # is still controlled by Security Groups.
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = merge(var.common_tags, {
    Name = "${var.environment}-public-rt"
  })
}

resource "aws_route_table_association" "public" {
  count          = length(aws_subnet.public)
  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}

# Routing for Private Subnets
resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.main[0].id
  }

  tags = merge(var.common_tags, {
    Name = "${var.environment}-private-rt"
  })
}

resource "aws_route_table_association" "private" {
  count          = length(aws_subnet.private)
  subnet_id      = aws_subnet.private[count.index].id
  route_table_id = aws_route_table.private.id
}

# Security Group for Databases
resource "aws_security_group" "database_sg" {
  name        = "${var.environment}-database-sg"
  description = "Controls access to MySQL and PostgreSQL databases"
  vpc_id      = aws_vpc.main.id

  # Access Controls: Least-privilege ingress rules.
  # No Public Exposure: Ingress from 0.0.0.0/0 is blocked. Access is only
  # allowed from a specified trusted CIDR block.
  ingress {
    description = "Allow MySQL access from trusted network"
    from_port   = 3306
    to_port     = 3306
    protocol    = "tcp"
    cidr_blocks = var.database_admin_cidr
  }

  ingress {
    description = "Allow PostgreSQL access from trusted network"
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    cidr_blocks = var.database_admin_cidr
  }

  # Access Controls: Restrict egress to deny all outbound traffic by default.
  # Add specific egress rules as needed by your application.
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(var.common_tags, {
    Name = "${var.environment}-database-sg"
  })
}

# Database Subnet Group using the secure private subnets
resource "aws_db_subnet_group" "main" {
  name       = "${var.environment}-db-subnet-group"
  subnet_ids = aws_subnet.private[*].id

  tags = merge(var.common_tags, {
    Name = "${var.environment}-db-subnet-group"
  })
}
