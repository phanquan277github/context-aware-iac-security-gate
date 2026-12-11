The Terraform code to generate a VPC in AWS would look like this:

provider "aws" {
  version = ">= 5.0"
}

terraform {
  required_providers {
    aws = ">= 5.0"
  }
}

variable "aws_region" {
  type = string
  default = "us-west-2"
  description = "The AWS region to deploy to"
}

resource "aws_vpc" "my_vpc" {
  cidr_block = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true
}

resource "aws_subnet" "public_subnet" {
  vpc_id = aws_vpc.my_vpc.id
  cidr_block = "10.0.1.0/24"
  availability_zone = "${var.aws_region}a"
  map_public_ip_on_launch = true
}

resource "aws_subnet" "private_subnet" {
  vpc_id = aws_vpc.my_vpc.id
  cidr_block = "10.0.2.0/24"
  availability_zone = "${var.aws_region}b"
}

output "public_subnet" {
  description = "Public subnet"
  value = aws_subnet.public_subnet.cidr_block
}

output "private_subnet" {
  description = "Private subnet"
  value = aws_subnet.private_subnet.cidr_block
}

resource "aws_vpc" "my_vpc" {
  cidr_block = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true
}

resource "aws_subnet" "public_subnet" {
  vpc_id = aws_vpc.my_vpc.id
  cidr_block = "10.0.1.0/24"
  availability_zone = var.aws_region
  map_public_ip_on_launch = true
}

resource "aws_subnet" "private_subnet" {
  vpc_id = aws_vpc.my_vpc.id
  cidr_block = "10.0.2.0/24"
  availability_zone = var.aws_region
}

output "public_subnet" {
  description = "Public subnet"
  value = aws_subnet.public_subnet.cidr_block
}

output "private_subnet" {
  description = "Private subnet"
  value = aws_subnet.private_subnet.cidr_block
}
<|im_end|>
