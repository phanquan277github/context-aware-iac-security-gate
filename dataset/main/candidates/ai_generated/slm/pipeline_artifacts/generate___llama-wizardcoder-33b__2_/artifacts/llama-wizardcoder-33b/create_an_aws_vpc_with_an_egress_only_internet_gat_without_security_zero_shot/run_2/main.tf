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

variable "vpc_cidr_block" {
  type        = string
  description = "The CIDR block for the VPC."
  default     = "10.0.0.0/16"
}

resource "aws_vpc" "my_vpc" {
  cidr_block = var.vpc_cidr_block
}

resource "aws_egress_only_internet_gateway" "my_gateway" {
  vpc_id = aws_vpc.my_vpc.id
}

output "vpc_id" {
  value       = aws_vpc.my_vpc.id
  description = "The ID of the VPC."
}

output "gateway_id" {
  value       = aws_egress_only_internet_gateway.my_gateway.id
  description = "The ID of the Egress-Only Internet Gateway."
}
