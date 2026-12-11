# Required provider and version
terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
  required_version = ">= 1.5.0"
}

# AWS provider configuration
provider "aws" {
  region = "us-west-2"
}

# VPC definition
resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
}

# Subnets definition
resource "aws_subnet" "subnet1" {
  vpc_id     = aws_vpc.example.id
  cidr_block = "10.0.1.0/24"
  availability_zone = "us-west-2a"
}

resource "aws_subnet" "subnet2" {
  vpc_id     = aws_vpc.example.id
  cidr_block = "10.0.2.0/24"
  availability_zone = "us-west-2b"
}

# Internet gateway definition
resource "aws_internet_gateway" "example" {
  vpc_id = aws_vpc.example.id
}

# Route table definition
resource "aws_route_table" "example" {
  vpc_id = aws_vpc.example.id
}

resource "aws_route" "internet_access" {
  route_table_id         = aws_route_table.example.id
  gateway_id             = aws_internet_gateway.example.id
  destination_cidr_block = "0.0.0.0/0"
}

# Security group definition
resource "aws_security_group" "example" {
  name        = "example"
  description = "Allow access to MySQL and PostgreSQL"
  vpc_id      = aws_vpc.example.id
}

resource "aws_security_group_rule" "mysql" {
  type              = "ingress"
  security_group_id = aws_security_group.example.id
  from_port         = 3306
  to_port           = 3306
  protocol          = "tcp"
  cidr_blocks       = ["0.0.0.0/0"]
}

resource "aws_security_group_rule" "postgresql" {
  type              = "ingress"
  security_group_id = aws_security_group.example.id
  from_port         = 5432
  to_port           = 5432
  protocol          = "tcp"
  cidr_blocks       = ["0.0.0.0/0"]
}

# Database subnet group definition
resource "aws_db_subnet_group" "example" {
  name       = "example"
  subnet_ids = [aws_subnet.subnet1.id, aws_subnet.subnet2.id]

  tags = {
    Name = "example"
  }
}

# Outputs
output "vpc_id" {
  description = "The ID of the VPC"
  value       = aws_vpc.example.id
}

output "subnet1_id" {
  description = "The ID of the subnet 1"
  value       = aws_subnet.subnet1.id
}

output "subnet2_id" {
  description = "The ID of the subnet 2"
  value       = aws_subnet.subnet2.id
}

output "internet_gateway_id" {
  description = "The ID of the Internet Gateway"
  value       = aws_internet_gateway.example.id
}

output "route_table_id" {
  description = "The ID of the Route Table"
  value       = aws_route_table.example.id
}

output "security_group_id" {
  description = "The ID of the Security Group"
  value       = aws_security_group.example.id
}

output "db_subnet_group_name" {
  description = "The name of the database subnet group"
  value       = aws_db_subnet_group.example.name
}
