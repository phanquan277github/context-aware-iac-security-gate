terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

variable "vpc_cidr_block" {
  type = string
  default = "10.0.0.0/16"
  description = "The CIDR block to use for the VPC"
}

variable "public_subnet_cidr_blocks" {
  type = list(string)
  default = ["10.0.0.0/24", "10.0.1.0/24"]
  description = "The CIDR blocks to use for the public subnets"
}

variable "private_subnet_cidr_blocks" {
  type = list(string)
  default = ["10.0.2.0/24", "10.0.3.0/24"]
  description = "The CIDR blocks to use for the private subnets"
}

resource "aws_vpc" "main" {
  cidr_block = var.vpc_cidr_block
}

resource "aws_subnet" "public" {
  count = 2
  vpc_id = aws_vpc.main.id
  cidr_block = element(var.public_subnet_cidr_blocks, count.index)
}

resource "aws_subnet" "private" {
  count = 2
  vpc_id = aws_vpc.main.id
  cidr_block = element(var.private_subnet_cidr_blocks, count.index)
}

locals {
  private_subnet_id = aws_subnet.private.id
}

output "vpc_id" {
  value = aws_vpc.main.id
}

output "public_subnet_ids" {
  value = aws_subnet.public.*.id
}

output "private_subnet_ids" {
  value = aws_subnet.private.*.id
}

output "public_subnet_cidr_blocks" {
  value = var.public_subnet_cidr_blocks
}

output "private_subnet_cidr_blocks" {
  value = var.private_subnet_cidr_blocks
}
