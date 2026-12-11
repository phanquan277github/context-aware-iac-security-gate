provider "aws" {
  region = "us-east-1"
}

resource "aws_vpc" "secure_vpc" {
  cidr_block = "10.0.0.0/16"

  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name = "Secure VPC"
  }
}

resource "aws_egress_only_internet_gateway" "secure_gateway" {
  vpc_id = aws_vpc.secure_vpc.id

  tags = {
    Name = "Secure Gateway"
  }
}
