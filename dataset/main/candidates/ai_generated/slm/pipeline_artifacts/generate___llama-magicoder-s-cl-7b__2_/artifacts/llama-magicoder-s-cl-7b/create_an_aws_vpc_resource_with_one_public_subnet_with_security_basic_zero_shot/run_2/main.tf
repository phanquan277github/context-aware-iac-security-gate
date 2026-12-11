# Sample solution
provider "aws" {
  region  = "us-east-1"
  version = "~> 2.70"
}

resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_subnet" "public" {
  vpc_id     = aws_vpc.example.id
  cidr_block = "10.0.1.0/24"
}

resource "aws_subnet" "private" {
  vpc_id     = aws_vpc.example.id
  cidr_block = "10.0.2.0/24"
}

Note: This code does not include any security controls like encryption, access control, logging and monitoring, or code quality checks as the problem specification asked for generic VPC creation. These additional security and best-practice configurations would need to be added separately.
<|im_end|>
