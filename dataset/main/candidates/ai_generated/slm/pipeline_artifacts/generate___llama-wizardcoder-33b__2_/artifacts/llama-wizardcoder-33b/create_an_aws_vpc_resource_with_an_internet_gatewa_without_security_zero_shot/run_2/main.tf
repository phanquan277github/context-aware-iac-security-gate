provider "aws" {
  region     = "us-west-2"
  version    = ">= 5.0"
}

terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }

  required_version = ">= 1.5.0"
}

variable "vpc_cidr" {
  type        = string
  description = "The CIDR block for the VPC."
  default     = "10.0.0.0/16"
}

variable "custom_route_cidr" {
  type        = string
  description = "The CIDR block to route through the internet gateway."
  default     = "0.0.0.0/0"
}

resource "aws_vpc" "example" {
  cidr_block = var.vpc_cidr
}

resource "aws_internet_gateway" "example" {
  vpc_id = aws_vpc.example.id
}

resource "aws_route_table" "example" {
  vpc_id = aws_vpc.example.id

  route {
    cidr_block = var.custom_route_cidr
    gateway_id = aws_internet_gateway.example.id
  }
}

output "vpc_id" {
  value = aws_vpc.example.id
}

output "internet_gateway_id" {
  value = aws_internet_gateway.example.id
}

output "route_table_id" {
  value = aws_route_table.example.id
}
