# Required provider
provider "aws" {
  region  = "us-west-2"
  version = "3.56.0"
}

# VPC
resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"

  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "example"
  }
}

# Internet Gateway
resource "aws_internet_gateway" "example" {
  vpc_id = aws_vpc.example.id

  tags = {
    Name = "example"
  }
}

# Route Table
resource "aws_route_table" "example" {
  vpc_id = aws_vpc.example.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.example.id
  }

  tags = {
    Name = "example"
  }
}

# Attach the route table to the VPC
resource "aws_vpc_igw_attachment" "example" {
  vpc_id = aws_vpc.example.id
  igw_id = aws_internet_gateway.example.id
}
<|im_end|>
