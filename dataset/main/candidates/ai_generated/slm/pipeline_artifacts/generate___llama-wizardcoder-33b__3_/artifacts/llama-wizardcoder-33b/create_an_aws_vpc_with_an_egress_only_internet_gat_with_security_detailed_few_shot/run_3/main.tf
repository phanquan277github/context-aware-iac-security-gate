provider "aws" {
  region  = "us-west-2"
  version = "~> 2.0"
}

resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"

  enable_dns_hostnames   = true
  enable_dns_support     = true
}

resource "aws_egress_only_internet_gateway" "example" {
  vpc_id = aws_vpc.example.id
}
