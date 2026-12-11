terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }

  required_version = ">= 1.5.0"
}

provider "aws" {
  region = "us-west-2"
}

variable "vpc_cidr" {
  type        = string
  description = "The CIDR block for the VPC."
  default     = "10.0.0.0/16"
}

variable "enable_ipv6" {
  type        = bool
  description = "If set to true, the VPC will have IPv6 enabled."
  default     = true
}

resource "aws_vpc" "example" {
  cidr_block       = var.vpc_cidr
  assign_generated_ipv6_cidr_block = var.enable_ipv6

  tags = {
    Name = "Example VPC"
  }
}

output "vpc_id" {
  value = aws_vpc.example.id
  description = "The ID of the VPC."
}
