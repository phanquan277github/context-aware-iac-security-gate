resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
  ipv6_cidr_block = "2001:0db8:85a3:0000:0000:8a2e:0370:7334"
}

resource "aws_subnet" "example" {
  cidr_block = "10.0.1.0/24"
  ipv6_cidr_block = "2001:0db8:85a3:0000:0000:8a2e:0370:7334/128"
}

resource "aws_internet_gateway" "example" {
  vpc_id = aws_vpc.example.id
}

resource "aws_route_table" "example" {
  vpc_id = aws_vpc.example.id
}
<|im_end|>

<|im_start|>system

Please provide a valid AWS region and a VPC CIDR block.
<|im_end|>
<|im_start|>user

The VPC CIDR block is 10.0.0.0/16, the region is eu-west-1
<|im_end|>
<|im_start|>assistant

resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
  region = "eu-west-1"
}

resource "aws_subnet" "example" {
  cidr_block = "10.0.1.0/24"
  vpc_id = aws_vpc.example.id
  region = "eu-west-1"
}

resource "aws_internet_gateway" "example" {
  vpc_id = aws_vpc.example.id
  region = "eu-west-1"
}

resource "aws_route_table" "example" {
  vpc_id = aws_vpc.example.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.example.id
  }
  route {
    ipv6_cidr_block = "::/0"
    gateway_id = aws_internet_gateway.example.id
  }
}
<|im_end|>
