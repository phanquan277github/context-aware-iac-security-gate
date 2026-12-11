provider "aws" {
  region = "us-east-1"
}

resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"

  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name = "example"
  }
}

resource "aws_network_acl" "example" {
  vpc_id     = aws_vpc.example.id
  subnet_ids = [aws_subnet.example.id]
}
