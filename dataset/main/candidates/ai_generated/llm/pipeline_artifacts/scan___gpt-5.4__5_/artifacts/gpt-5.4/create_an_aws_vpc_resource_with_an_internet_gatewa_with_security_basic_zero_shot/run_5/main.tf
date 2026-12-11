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
  description = "Environment name for tagging."
  type        = string
  default     = "dev"
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "route_destination_cidr_block" {
  description = "Specific CIDR block to route through the Internet Gateway."
  type        = string
  default     = "203.0.113.0/24"
}

resource "aws_vpc" "secure_vpc" {
  cidr_block                           = var.vpc_cidr
  enable_dns_support                   = true
  enable_dns_hostnames                 = true
  assign_generated_ipv6_cidr_block     = false
  instance_tenancy                     = "default"

  tags = {
    Name = "secure-vpc"
  }
}

resource "aws_internet_gateway" "secure_igw" {
  vpc_id = aws_vpc.secure_vpc.id

  tags = {
    Name = "secure-vpc-igw"
  }
}

resource "aws_route_table" "custom_route_table" {
  vpc_id = aws_vpc.secure_vpc.id

  tags = {
    Name = "secure-custom-route-table"
  }
}

resource "aws_route" "specific_cidr_via_igw" {
  route_table_id         = aws_route_table.custom_route_table.id
  destination_cidr_block = var.route_destination_cidr_block
  gateway_id             = aws_internet_gateway.secure_igw.id
}
