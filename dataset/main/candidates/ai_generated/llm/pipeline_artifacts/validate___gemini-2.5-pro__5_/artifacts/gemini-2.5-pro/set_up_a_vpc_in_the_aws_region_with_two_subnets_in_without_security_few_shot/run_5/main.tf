terraform {
  required_version = ">= 1.5.0"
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
  description = "AWS region for the resources."
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "A name for the project to prefix resources."
  type        = string
  default     = "db-project"
}

variable "vpc_cidr_block" {
  description = "The CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "subnet_cidr_blocks" {
  description = "A map of availability zones to CIDR blocks for the public subnets."
  type        = map(string)
  default = {
    "a" = "10.0.1.0/24"
    "b" = "10.0.2.0/24"
  }
}

# Data source to get available availability zones in the current region
data "aws_availability_zones" "available" {
  state = "available"
}

# --- VPC and Networking ---

resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr_block
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name = "${var.project_name}-vpc"
  }
}

resource "aws_subnet" "main" {
  # Create a subnet for each CIDR block defined in the variable
  for_each = var.subnet_cidr_blocks

  vpc_id                  = aws_vpc.main.id
  cidr_block              = each.value
  availability_zone       = "${data.aws_availability_zones.available.names[index(keys(var.subnet_cidr_blocks), each.key)]}"
  map_public_ip_on_launch = true

  tags = {
    Name = "${var.project_name}-subnet-${each.key}"
  }
}

resource "aws_internet_gateway" "main" {
  tags = {
    Name = "${var.project_name}-igw"
  }
}

resource "aws_vpc_internet_gateway_attachment" "main" {
  vpc_id              = aws_vpc.main.id
  internet_gateway_id = aws_internet_gateway.main.id
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${var.project_name}-public-rt"
  }
}

resource "aws_route" "public_internet_access" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.main.id
}

resource "aws_route_table_association" "public" {
  for_each = aws_subnet.main

  subnet_id      = each.value.id
  route_table_id = aws_route_table.public.id
}

# --- Database Security and Subnet Group ---

resource "aws_security_group" "database_access" {
  name        = "${var.project_name}-db-access-sg"
  description = "Allow inbound traffic for MySQL and PostgreSQL"
  vpc_id      = aws_vpc.main.id

  # Ingress rule for MySQL
  ingress {
    from_port   = 3306
    to_port     = 3306
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "Allow MySQL access from anywhere"
  }

  # Ingress rule for PostgreSQL
  ingress {
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "Allow PostgreSQL access from anywhere"
  }

  # Egress rule to allow all outbound traffic
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.project_name}-db-access-sg"
  }
}

resource "aws_db_subnet_group" "main" {
  name       = "${var.project_name}-db-subnet-group"
  subnet_ids = [for s in aws_subnet.main : s.id]

  tags = {
    Name = "${var.project_name}-db-subnet-group"
  }
}

# --- Outputs ---

output "vpc_id" {
  description = "The ID of the created VPC."
  value       = aws_vpc.main.id
}

output "subnet_ids" {
  description = "A list of the created subnet IDs."
  value       = [for s in aws_subnet.main : s.id]
}

output "database_security_group_id" {
  description = "The ID of the security group for database access."
  value       = aws_security_group.database_access.id
}

output "db_subnet_group_name" {
  description = "The name of the database subnet group."
  value       = aws_db_subnet_group.main.name
}
