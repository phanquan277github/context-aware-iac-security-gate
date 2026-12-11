terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"

  tags = {
    Name = "example-vpc"
  }
}

resource "aws_internet_gateway" "example" {
  vpc_id = aws_vpc.example.id

  tags = {
    Name = "example-igw"
  }
}

resource "aws_route_table" "example" {
  vpc_id = aws_vpc.example.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.example.id
  }

  tags = {
    Name = "example-route-table"
  }
}

resource "aws_subnet" "example" {
  cidr_block = "10.0.1.0/24"
  vpc_id     = aws_vpc.example.id

  tags = {
    Name = "example-subnet"
  }
}

resource "aws_route_table_association" "example" {
  subnet_id      = aws_subnet.example.id
  route_table_id = aws_route_table.example.id
}

output "vpc_id" {
  value = aws_vpc.example.id
}

output "vpc_cidr_block" {
  value = aws_vpc.example.cidr_block
}

output "internet_gateway_id" {
  value = aws_internet_gateway.example.id
}

output "route_table_id" {
  value = aws_route_table.example.id
}

output "subnet_id" {
  value = aws_subnet.example.id
}

output "subnet_cidr_block" {
  value = aws_subnet.example.cidr_block
}
