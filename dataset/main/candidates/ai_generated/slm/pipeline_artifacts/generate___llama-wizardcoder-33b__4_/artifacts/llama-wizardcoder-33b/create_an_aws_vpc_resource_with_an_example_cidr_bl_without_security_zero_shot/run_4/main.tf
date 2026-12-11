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
  description = "The CIDR block for the VPC."
  default     = "10.0.0.0/16"
}

variable "enable_ipv6" {
  description = "Whether to enable IPv6 in the VPC."
  default     = true
}

resource "aws_vpc" "example" {
  cidr_block                      = var.vpc_cidr_block
  assign_generated_ipv6_cidr_block = var.enable_ipv6

  tags = {
    Name = "example-vpc"
  }
}

output "vpc_id" {
  value = aws_vpc.example.id
}
