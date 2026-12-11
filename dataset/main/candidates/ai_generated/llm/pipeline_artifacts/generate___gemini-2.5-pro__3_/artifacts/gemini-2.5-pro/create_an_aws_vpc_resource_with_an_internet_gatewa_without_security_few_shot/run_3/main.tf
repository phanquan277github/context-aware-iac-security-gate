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

variable "vpc_cidr_block" {
  description = "CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "destination_cidr_block" {
  description = "The destination CIDR block for the custom route."
  type        = string
  default     = "0.0.0.0/0"
}

variable "project_name" {
  description = "Name of the project or application."
  type        = string
  default     = "my-app"
}

# Creates the Virtual Private Cloud (VPC)
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr_block
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name = "${var.project_name}-vpc"
  }
}

# Creates the Internet Gateway to allow communication between the VPC and the internet
resource "aws_internet_gateway" "main" {
  tags = {
    Name = "${var.project_name}-igw"
  }
}

# Attaches the Internet Gateway to the VPC
resource "aws_internet_gateway_attachment" "main" {
  internet_gateway_id = aws_internet_gateway.main.id
  vpc_id              = aws_vpc.main.id
}

# Creates a custom route table for the VPC
resource "aws_route_table" "custom" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${var.project_name}-custom-rt"
  }
}

# Creates a route in the custom route table that directs specified traffic to the Internet Gateway
resource "aws_route" "internet_access" {
  route_table_id         = aws_route_table.custom.id
  destination_cidr_block = var.destination_cidr_block
  gateway_id             = aws_internet_gateway.main.id

  # Ensure the Internet Gateway is attached to the VPC before creating the route
  depends_on = [aws_internet_gateway_attachment.main]
}

output "vpc_id" {
  description = "The ID of the VPC."
  value       = aws_vpc.main.id
}

output "internet_gateway_id" {
  description = "The ID of the Internet Gateway."
  value       = aws_internet_gateway.main.id
}

output "custom_route_table_id" {
  description = "The ID of the custom route table."
  value       = aws_route_table.custom.id
}
