provider "aws" {
  version = ">= 5.0"
  region  = "us-east-1"
}

terraform {
  required_providers {
    aws = ">= 5.0"
  }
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
<|im_end|>
```

This example creates a VPC, an Internet Gateway, a route table, and associates the route table with a subnet. It is a simple setup, but it shows how to create and use AWS resources in a Terraform configuration.
