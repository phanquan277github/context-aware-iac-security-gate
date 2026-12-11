provider "aws" {
  version = "~> 5.0"
  region  = "us-west-2"
}

variable "vpc_name" {
  type        = string
  description = "Name of the VPC"
}

variable "vpc_cidr" {
  type        = string
  default     = "10.0.0.0/16"
  description = "CIDR block for the VPC"
}

resource "aws_vpc" "example" {
  cidr_block = var.vpc_cidr
  tags = {
    Name = var.vpc_name
  }
}

resource "aws_internet_gateway" "example" {
  vpc_id = aws_vpc.example.id
}

resource "aws_egress_only_internet_gateway" "example" {
  vpc_id = aws_vpc.example.id
}

output "vpc_id" {
  value = aws_vpc.example.id
}

output "igw_id" {
  value = aws_internet_gateway.example.id
}

output "eigw_id" {
  value = aws_egress_only_internet_gateway.example.id
}
<|im_end|>
