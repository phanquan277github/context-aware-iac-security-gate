provider "aws" {
  region = "us-east-1"
}

resource "aws_vpc" "my_vpc" {
  cidr_block = "10.0.0.0/16"

  enable_dns_support   = true
  enable_dns_hostnames = true
}

resource "aws_egress_only_internet_gateway" "my_eoigw" {
  vpc_id = aws_vpc.my_vpc.id
}
