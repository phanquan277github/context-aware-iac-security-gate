provider "aws" {
  region = "us-west-2"
}

resource "aws_vpc" "example_vpc" {
  cidr_block = "10.0.0.0/16"

  tags = {
    Name = "example-vpc"
  }
}

resource "aws_egress_only_internet_gateway" "example_eoigw" {
  vpc_id = aws_vpc.example_vpc.id

  tags = {
    Name = "example-eoigw"
  }
}
