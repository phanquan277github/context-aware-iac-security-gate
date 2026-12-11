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
  description = "The AWS region to deploy the resources in."
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "A name for the project to prefix resource names."
  type        = string
  default     = "db-project"
}

variable "vpc_cidr_block" {
  description = "The CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "subnet_cidr_blocks" {
  description = "A list of CIDR blocks for the public subnets."
  type        = list(string)
  default     = ["10.0.1.0/24", "10.0.2.0/24"]
}

variable "availability_zones" {
  description = "A list of Availability Zones to create the subnets in."
  type        = list(string)
  default     = ["us-east-1a", "us-east-1b"]
}

locals {
  # Create a map of AZ to CIDR block for easy iteration.
  # This assumes the lengths of var.availability_zones and var.subnet_cidr_blocks are the same.
  subnets = zipmap(var.availability_zones, var.subnet_cidr_blocks)

  tags = {
    Project   = var.project_name
    ManagedBy = "Terraform"
  }
}

#------------------------------------------------------------------------------
# VPC and Networking
#------------------------------------------------------------------------------

resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr_block
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(
    local.tags,
    {
      Name = "${var.project_name}-vpc"
    }
  )
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = merge(
    local.tags,
    {
      Name = "${var.project_name}-igw"
    }
  )
}

resource "aws_subnet" "public" {
  for_each = local.subnets

  vpc_id                  = aws_vpc.main.id
  cidr_block              = each.value
  availability_zone       = each.key
  map_public_ip_on_launch = true

  tags = merge(
    local.tags,
    {
      Name = "${var.project_name}-public-subnet-${each.key}"
    }
  )
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = merge(
    local.tags,
    {
      Name = "${var.project_name}-public-rt"
    }
  )
}

resource "aws_route_table_association" "public" {
  for_each = aws_subnet.public

  subnet_id      = each.value.id
  route_table_id = aws_route_table.public.id
}

#------------------------------------------------------------------------------
# Security and Database Groups
#------------------------------------------------------------------------------

resource "aws_security_group" "database_access" {
  name        = "${var.project_name}-db-access-sg"
  description = "Allow access to MySQL and PostgreSQL ports"
  vpc_id      = aws_vpc.main.id

  ingress {
    description = "Allow MySQL access from anywhere"
    from_port   = 3306
    to_port     = 3306
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "Allow PostgreSQL access from anywhere"
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port        = 0
    to_port          = 0
    protocol         = "-1" # All protocols
    cidr_blocks      = ["0.0.0.0/0"]
    ipv6_cidr_blocks = ["::/0"]
  }

  tags = merge(
    local.tags,
    {
      Name = "${var.project_name}-db-access-sg"
    }
  )
}

resource "aws_db_subnet_group" "main" {
  name       = "${var.project_name}-db-subnet-group"
  subnet_ids = [for s in aws_subnet.public : s.id]

  tags = merge(
    local.tags,
    {
      Name = "${var.project_name}-db-subnet-group"
    }
  )
}

#------------------------------------------------------------------------------
# Outputs
#------------------------------------------------------------------------------

output "vpc_id" {
  description = "The ID of the created VPC."
  value       = aws_vpc.main.id
}

output "vpc_cidr_block" {
  description = "The CIDR block of the VPC."
  value       = aws_vpc.main.cidr_block
}

output "public_subnet_ids" {
  description = "A list of the public subnet IDs."
  value       = [for s in aws_subnet.public : s.id]
}

output "public_subnet_cidrs" {
  description = "A map of AZ to CIDR for the public subnets."
  value       = { for k, v in aws_subnet.public : v.availability_zone => v.cidr_block }
}

output "db_security_group_id" {
  description = "The ID of the security group for database access."
  value       = aws_security_group.database_access.id
}

output "db_subnet_group_name" {
  description = "The name of the database subnet group."
  value       = aws_db_subnet_group.main.name
}
