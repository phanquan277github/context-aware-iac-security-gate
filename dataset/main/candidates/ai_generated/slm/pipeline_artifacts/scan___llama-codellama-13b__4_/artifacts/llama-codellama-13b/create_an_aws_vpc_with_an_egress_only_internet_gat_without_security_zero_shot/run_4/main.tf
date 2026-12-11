provider "aws" {
  region = "us-east-1"
}

locals {
  vpc_name = "my-vpc"
}

resource "aws_vpc" "this" {
  cidr_block = "10.0.0.0/16"
  instance_tenancy = "default"
  enable_dns_support = true
  enable_dns_hostnames = true
}

resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id
}

resource "aws_subnet" "this" {
  cidr_block = "10.0.0.0/24"
  vpc_id = aws_vpc.this.id
  map_public_ip_on_launch = true
}

output "vpc_id" {
  value = aws_vpc.this.id
}

output "vpc_cidr_block" {
  value = aws_vpc.this.cidr_block
}

output "internet_gateway_id" {
  value = aws_internet_gateway.this.id
}

output "subnet_id" {
  value = aws_subnet.this.id
}
