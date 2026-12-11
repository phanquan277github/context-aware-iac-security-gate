terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
  required_version = ">= 1.5"
}

provider "aws" {
  region = "us-west-2"
}

variable "vpc_cidr_block" {
  type        = string
  description = "The IPv4 CIDR block for the VPC."
  default     = "10.0.0.0/16"
}

variable "enable_ipv6" {
  type        = bool
  description = "Whether to enable IPv6 for the VPC."
  default     = true
}

resource "aws_vpc" "example_vpc" {
  cidr_block                       = var.vpc_cidr_block
  assign_generated_ipv6_cidr_block = var.enable_ipv6

  tags = {
    Name = "Example VPC"
  }
}

output "vpc_id" {
  value = aws_vpc.example_vpc.id
}
