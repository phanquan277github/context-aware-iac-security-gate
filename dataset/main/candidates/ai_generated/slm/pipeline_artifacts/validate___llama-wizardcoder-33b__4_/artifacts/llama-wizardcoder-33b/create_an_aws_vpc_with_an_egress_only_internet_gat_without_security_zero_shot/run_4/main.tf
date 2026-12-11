provider "aws" {
  version = ">= 5.0"
  region  = "us-west-2"
}

variable "vpc_cidr_block" {
  type        = string
  description = "CIDR block for the VPC."
}

resource "aws_vpc" "main" {
  cidr_block = var.vpc_cidr_block
}

resource "aws_egress_only_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id
}

output "vpc_id" {
  value = aws_vpc.main.id
}

output "egress_only_igw_id" {
  value = aws_egress_only_internet_gateway.main.id
}
