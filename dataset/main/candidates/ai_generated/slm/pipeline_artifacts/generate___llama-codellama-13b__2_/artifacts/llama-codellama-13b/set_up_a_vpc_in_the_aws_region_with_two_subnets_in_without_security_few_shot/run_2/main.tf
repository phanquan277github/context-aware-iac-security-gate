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
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
}

variable "vpc_name" {
  description = "Name of the VPC"
  type        = string
}

variable "cidr_block" {
  description = "CIDR block for the VPC"
  type        = string
}

variable "az_1" {
  description = "Availability zone 1"
  type        = string
}

variable "az_2" {
  description = "Availability zone 2"
  type        = string
}

variable "subnet_cidr_1" {
  description = "CIDR block for subnet 1"
  type        = string
}

variable "subnet_cidr_2" {
  description = "CIDR block for subnet 2"
  type        = string
}

resource "aws_vpc" "main" {
  cidr_block = var.cidr_block

  tags = {
    Name = var.vpc_name
  }
}

resource "aws_subnet" "subnet_1" {
  cidr_block = var.subnet_cidr_1
  availability_zone = var.az_1
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "subnet_1"
  }
}

resource "aws_subnet" "subnet_2" {
  cidr_block = var.subnet_cidr_2
  availability_zone = var.az_2
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "subnet_2"
  }
}

resource "aws_db_subnet_group" "main" {
  name = "${aws_vpc.main.name}_subnet_group"
  subnet_ids = [aws_subnet.subnet_1.id, aws_subnet.subnet_2.id]

  tags = {
    Name = "main_subnet_group"
  }
}

resource "aws_security_group" "database" {
  name        = "database"
  description = "Allow access to MySQL and PostgreSQL databases"
  vpc_id      = aws_vpc.main.id

  ingress {
    from_port   = 3306
    to_port     = 3306
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "database"
  }
}

output "vpc_id" {
  description = "ID of the VPC"
  value       = aws_vpc.main.id
}

output "subnet_1_id" {
  description = "ID of subnet 1"
  value       = aws_subnet.subnet_1.id
}

output "subnet_2_id" {
  description = "ID of subnet 2"
  value       = aws_subnet.subnet_2.id
}

output "subnet_group_name" {
  description = "Name of the database subnet group"
  value       = aws_db_subnet_group.main.name
}

output "security_group_id" {
  description = "ID of the database security group"
  value       = aws_security_group.database.id
}
