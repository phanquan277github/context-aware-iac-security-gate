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

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "vpc_name" {
  description = "Name tag for the VPC"
  type        = string
  default     = "main-vpc"
}

variable "route_destination_cidr" {
  description = "Destination CIDR block for the route through the Internet Gateway"
  type        = string
  default     = "0.0.0.0/0"
}

variable "environment" {
  description = "Environment tag for resources"
  type        = string
  default     = "development"
}

resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name        = var.vpc_name
    Environment = var.environment
  }
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name        = "${var.vpc_name}-igw"
    Environment = var.environment
  }
}

resource "aws_route_table" "custom" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name        = "${var.vpc_name}-custom-rt"
    Environment = var.environment
  }
}

resource "aws_route" "internet_gateway" {
  route_table_id         = aws_route_table.custom.id
  destination_cidr_block = var.route_destination_cidr
  gateway_id             = aws_internet_gateway.main.id
}

output "vpc_id" {
  description = "ID of the created VPC"
  value       = aws_vpc.main.id
}

output "vpc_cidr_block" {
  description = "CIDR block of the VPC"
  value       = aws_vpc.main.cidr_block
}

output "internet_gateway_id" {
  description = "ID of the Internet Gateway"
  value       = aws_internet_gateway.main.id
}

output "route_table_id" {
  description = "ID of the custom route table"
  value       = aws_route_table.custom.id
}

output "route_destination_cidr" {
  description = "Destination CIDR block configured in the route"
  value       = aws_route.internet_gateway.destination_cidr_block
}
