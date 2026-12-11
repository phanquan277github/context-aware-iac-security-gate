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
  type        = string
  description = "The AWS region to create resources in."
  default     = "us-east-1"
}

variable "vpc_cidr_block" {
  type        = string
  description = "The IPv4 CIDR block for the VPC."
  default     = "10.0.0.0/16"
}

variable "vpc_name" {
  type        = string
  description = "The name for the VPC."
  default     = "main-vpc"
}

resource "aws_vpc" "main" {
  cidr_block = var.vpc_cidr_block

  # Requests an Amazon-provided IPv6 CIDR block.
  assign_generated_ipv6_cidr_block = true

  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name        = var.vpc_name
    Terraform   = "true"
    Environment = "production"
  }
}

output "vpc_id" {
  description = "The ID of the VPC."
  value       = aws_vpc.main.id
}

output "vpc_arn" {
  description = "The ARN of the VPC."
  value       = aws_vpc.main.arn
}

output "vpc_ipv4_cidr_block" {
  description = "The IPv4 CIDR block of the VPC."
  value       = aws_vpc.main.cidr_block
}

output "vpc_ipv6_cidr_block" {
  description = "The IPv6 CIDR block of the VPC."
  value       = aws_vpc.main.ipv6_cidr_block
}

output "vpc_ipv6_association_id" {
  description = "The association ID for the IPv6 CIDR block."
  value       = aws_vpc.main.ipv6_association_id
}

output "vpc_default_route_table_id" {
  description = "The ID of the main route table associated with this VPC."
  value       = aws_vpc.main.main_route_table_id
}
