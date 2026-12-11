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

  default_tags {
    tags = {
      Name        = "secure-vpc-stack"
      Environment = var.environment
      ManagedBy   = "Terraform"
    }
  }
}

variable "aws_region" {
  description = "AWS region for deployment"
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "dev"
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "igw_route_cidr" {
  description = "Specific CIDR block to route through the Internet Gateway"
  type        = string
  default     = "203.0.113.0/24"
}

resource "aws_vpc" "main" {
  cidr_block                       = var.vpc_cidr
  enable_dns_support               = true
  enable_dns_hostnames             = true
  assign_generated_ipv6_cidr_block = false

  tags = {
    Name = "${var.environment}-main-vpc"
  }
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${var.environment}-main-igw"
  }
}

resource "aws_route_table" "custom" {
  vpc_id = aws_vpc.main.id

  # Route only the explicitly requested CIDR through the Internet Gateway.
  route {
    cidr_block = var.igw_route_cidr
    gateway_id = aws_internet_gateway.main.id
  }

  tags = {
    Name = "${var.environment}-custom-route-table"
  }
}
