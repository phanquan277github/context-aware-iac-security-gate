# This script is written in HCL (HashiCorp Configuration Language)

terraform {
  required_version = ">= 0.13"
}

provider "aws" {
  region  = "us-west-2"
  profile = "default"
}

resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_internet_gateway" "example" {
  vpc_id = aws_vpc.example.id
}

resource "aws_route_table" "example" {
  vpc_id = aws_vpc.example.id
}

resource "aws_route_table_association" "example" {
  subnet_id      = aws_subnet.example.id
  route_table_id = aws_route_table.example.id
}

resource "aws_subnet" "example" {
  vpc_id     = aws_vpc.example.id
  cidr_block = "10.0.1.0/24"
}
<|im_end|>

This Terraform script will create a VPC with a route table and a subnet in the us-west-2 region. The Internet Gateway and the route table association are also created.
