provider "aws" {
  region  = "us-west-2"
  version = "~> 2.0"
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
    cidr_block = "10.1.0.0/16"
    gateway_id = aws_internet_gateway.example.id
  }

  tags = {
    Name = "example-rtb"
  }
}
