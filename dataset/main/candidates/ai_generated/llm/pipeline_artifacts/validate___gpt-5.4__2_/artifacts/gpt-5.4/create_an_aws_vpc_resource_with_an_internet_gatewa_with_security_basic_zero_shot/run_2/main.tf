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
  description = "AWS region for resources."
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Deployment environment tag."
  type        = string
  default     = "dev"
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "igw_route_destination_cidr" {
  description = "Specific CIDR block routed through the Internet Gateway."
  type        = string
  default     = "203.0.113.0/24"
}

resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "main-vpc"
  }
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "main-igw"
  }
}

resource "aws_route_table" "custom" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "custom-route-table"
  }
}

# Route only the specified CIDR through the Internet Gateway.
resource "aws_route" "specific_cidr_via_igw" {
  route_table_id         = aws_route_table.custom.id
  destination_cidr_block = var.igw_route_destination_cidr
  gateway_id             = aws_internet_gateway.main.id
}
