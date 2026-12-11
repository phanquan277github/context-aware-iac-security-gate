# Sample Terraform Code

provider "aws" {
  version = ">= 5.0"
  region  = "us-east-1"
}

variable "aws_region" {
  description = "The AWS region to deploy the VPC into"
  default     = "us-east-1"
}

variable "vpc_name" {
  description = "The name to use for the VPC"
  default     = "my-vpc"
}

resource "aws_vpc" "main" {
  cidr_block = "10.0.0.0/16"

  tags = {
    Name = var.vpc_name
  }
}

resource "aws_subnet" "public" {
  count             = 1
  vpc_id            = aws_vpc.main.id
  cidr_block        = cidrsubnet(aws_vpc.main.cidr_block, 8, count.index)
  availability_zone = "us-east-1a"

  tags = {
    Name = "${var.vpc_name}-public-${count.index}"
  }
}

resource "aws_subnet" "private" {
  count             = 1
  vpc_id            = aws_vpc.main.id
  cidr_block        = cidrsubnet(aws_vpc.main.cidr_block, 8, count.index + 1)
  availability_zone = "us-east-1a"

  tags = {
    Name = "${var.vpc_name}-private-${count.index}"
  }
}

output "public_subnet_ids" {
  value = aws_subnet.public.*.id
}

output "private_subnet_ids" {
  value = aws_subnet.private.*.id
}
<|im_end|>
