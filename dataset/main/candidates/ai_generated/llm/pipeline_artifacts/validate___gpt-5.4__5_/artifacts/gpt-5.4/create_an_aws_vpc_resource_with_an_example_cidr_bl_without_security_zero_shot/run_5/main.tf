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
  description = "AWS region where the VPC will be created."
  type        = string
  default     = "us-east-1"
}

variable "vpc_cidr_block" {
  description = "IPv4 CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "vpc_name" {
  description = "Name tag for the VPC."
  type        = string
  default     = "example-vpc"
}

resource "aws_vpc" "example" {
  cidr_block                       = var.vpc_cidr_block
  assign_generated_ipv6_cidr_block = true
  enable_dns_support               = true
  enable_dns_hostnames             = true

  tags = {
    Name = var.vpc_name
  }
}

output "vpc_id" {
  description = "ID of the created VPC."
  value       = aws_vpc.example.id
}

output "vpc_arn" {
  description = "ARN of the created VPC."
  value       = aws_vpc.example.arn
}

output "vpc_cidr_block" {
  description = "IPv4 CIDR block of the created VPC."
  value       = aws_vpc.example.cidr_block
}

output "vpc_ipv6_cidr_block" {
  description = "IPv6 CIDR block assigned to the VPC."
  value       = aws_vpc.example.ipv6_cidr_block
}
