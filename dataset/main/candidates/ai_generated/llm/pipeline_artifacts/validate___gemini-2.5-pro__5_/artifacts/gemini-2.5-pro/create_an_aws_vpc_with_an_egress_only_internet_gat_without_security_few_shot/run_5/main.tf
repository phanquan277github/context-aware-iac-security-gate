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
  description = "AWS region for the resources"
  type        = string
  default     = "us-east-1"
}

variable "vpc_cidr_block" {
  description = "IPv4 CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "project_name" {
  description = "Name of the project for tagging resources"
  type        = string
  default     = "egress-only-vpc-project"
}

# Create a new VPC with an assigned IPv6 CIDR block
resource "aws_vpc" "main" {
  cidr_block = var.vpc_cidr_block

  # Egress-Only Internet Gateways are for IPv6, so an IPv6 CIDR block must be associated
  assign_generated_ipv6_cidr_block = true

  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "${var.project_name}-vpc"
  }
}

# Create an Egress-Only Internet Gateway for the VPC
resource "aws_egress_only_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${var.project_name}-eigw"
  }
}

# Example of a route table and route for the Egress-Only Internet Gateway
# A route table is needed for the EIGW to be useful
resource "aws_route_table" "main" {
  vpc_id = aws_vpc.main.id

  route {
    # Route all outbound IPv6 traffic to the Egress-Only Internet Gateway
    ipv6_cidr_block              = "::/0"
    egress_only_gateway_id = aws_egress_only_internet_gateway.main.id
  }

  tags = {
    Name = "${var.project_name}-rt"
  }
}

output "vpc_id" {
  description = "The ID of the VPC"
  value       = aws_vpc.main.id
}

output "vpc_ipv6_cidr_block" {
  description = "The assigned IPv6 CIDR block for the VPC"
  value       = aws_vpc.main.ipv6_cidr_block
}

output "egress_only_internet_gateway_id" {
  description = "The ID of the Egress-Only Internet Gateway"
  value       = aws_egress_only_internet_gateway.main.id
}

output "route_table_id" {
  description = "The ID of the main route table with the egress-only route"
  value       = aws_route_table.main.id
}
