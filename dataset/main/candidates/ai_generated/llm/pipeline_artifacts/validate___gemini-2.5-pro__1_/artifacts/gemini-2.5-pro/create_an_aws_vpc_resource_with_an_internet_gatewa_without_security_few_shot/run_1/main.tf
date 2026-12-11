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
  description = "A name prefix for created resources."
  type        = string
  default     = "my-project"
}

variable "vpc_cidr_block" {
  description = "The CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "igw_destination_cidr_block" {
  description = "The destination CIDR block for the internet gateway route. Defaults to all traffic."
  type        = string
  default     = "0.0.0.0/0"
}

# Create the main Virtual Private Cloud (VPC)
resource "aws_vpc" "main" {
  cidr_block = var.vpc_cidr_block

  tags = {
    Name = "${var.project_name}-vpc"
  }
}

# Create an Internet Gateway to allow communication with the internet
resource "aws_internet_gateway" "main" {
  tags = {
    Name = "${var.project_name}-igw"
  }
}

# Attach the Internet Gateway to the VPC
resource "aws_internet_gateway_attachment" "main" {
  internet_gateway_id = aws_internet_gateway.main.id
  vpc_id              = aws_vpc.main.id
}

# Create a custom route table for the VPC
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${var.project_name}-public-rt"
  }
}

# Create a route in the custom route table that directs internet-bound traffic to the Internet Gateway
resource "aws_route" "public_internet_access" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = var.igw_destination_cidr_block
  gateway_id             = aws_internet_gateway.main.id

  # Explicitly depend on the IGW attachment to ensure it's ready before creating the route
  depends_on = [aws_internet_gateway_attachment.main]
}

output "vpc_id" {
  description = "The ID of the created VPC."
  value       = aws_vpc.main.id
}

output "internet_gateway_id" {
  description = "The ID of the created Internet Gateway."
  value       = aws_internet_gateway.main.id
}

output "public_route_table_id" {
  description = "The ID of the custom public route table."
  value       = aws_route_table.public.id
}
