provider "aws" {
  region = var.region
}

resource "aws_vpc" "my_vpc" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_subnet" "public" {
  cidr_block = cidrsubnet(aws_vpc.my_vpc.cidr_block, 8, 1)
  vpc_id     = aws_vpc.my_vpc.id
}

resource "aws_subnet" "private" {
  cidr_block = cidrsubnet(aws_vpc.my_vpc.cidr_block, 8, 2)
  vpc_id     = aws_vpc.my_vpc.id
}
