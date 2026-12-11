provider "aws" {
  version = ">= 5.0"
}

variable "aws_region" {
  type = string
  description = "The AWS region to deploy to"
  default = "us-east-1"
}

variable "vpc_name" {
  type = string
  description = "Name of the VPC"
  default = "my_vpc"
}

provider "aws" {
  region = var.aws_region
}

resource "aws_vpc" "my_vpc" {
  cidr_block = "10.0.0.0/16"
  enable_dns_support = true
  enable_dns_hostnames = true
  tags = {
    Name = var.vpc_name
  }
}

resource "aws_internet_gateway" "my_vpc_igw" {
  vpc_id = aws_vpc.my_vpc.id
}

resource "aws_egress_only_internet_gateway" "my_egw_igw" {
  vpc_id = aws_vpc.my_vpc.id
  tags = {
    Name = "${var.vpc_name}-egw-igw"
  }
}

output "vpc_id" {
  value = aws_vpc.my_vpc.id
  description = "VPC ID"
}

output "igw_id" {
  value = aws_internet_gateway.my_vpc_igw.id
  description = "Internet Gateway ID"
}

output "egw_igw_id" {
  value = aws_egress_only_internet_gateway.my_egw_igw.id
  description = "Egress Only Internet Gateway ID"
}
<|im_end|>
