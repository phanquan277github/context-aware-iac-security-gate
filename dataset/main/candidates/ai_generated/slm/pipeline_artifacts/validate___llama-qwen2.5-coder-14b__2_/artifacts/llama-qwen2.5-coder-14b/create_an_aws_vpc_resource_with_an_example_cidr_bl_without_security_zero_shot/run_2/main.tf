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
  region = "us-west-2"
}

variable "vpc_cidr_block" {
  type        = string
  description = "The CIDR block for the VPC"
  default     = "10.0.0.0/16"
}

resource "aws_vpc" "example_vpc" {
  cidr_block           = var.vpc_cidr_block
  enable_dns_support   = true
  enable_dns_hostnames = true
  enable_ipv6          = true

  tags = {
    Name = "ExampleVPC"
  }
}

output "vpc_id" {
  description = "The ID of the created VPC"
  value       = aws_vpc.example_vpc.id
}

output "vpc_cidr_block" {
  description = "The CIDR block of the created VPC"
  value       = aws_vpc.example_vpc.cidr_block
}

output "vpc_ipv6_block" {
  description = "The IPv6 CIDR block of the created VPC"
  value       = aws_vpc.example_vpc.ipv6_cidr_block
}
