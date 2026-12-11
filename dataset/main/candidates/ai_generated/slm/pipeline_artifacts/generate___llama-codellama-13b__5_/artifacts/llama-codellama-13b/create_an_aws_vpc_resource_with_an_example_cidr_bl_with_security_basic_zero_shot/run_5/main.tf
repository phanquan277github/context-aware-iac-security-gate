provider "aws" {
  region = "us-east-1"
}

resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
  ipv6_cidr_block = "2001:cdba:1234:5678::/56"
  enable_dns_hostnames = true

  tags = {
    Name = "example-vpc"
  }
}

resource "aws_subnet" "example_subnet" {
  cidr_block = "10.0.1.0/24"
  ipv6_cidr_block = "2001:cdba:1234:5678::/64"
  vpc_id = aws_vpc.example.id
  map_public_ip_on_launch = false
  assign_ipv6_address_on_creation = true

  tags = {
    Name = "example-subnet"
  }
}

resource "aws_security_group" "example_sg" {
  vpc_id = aws_vpc.example.id

  ingress {
    from_port = 22
    to_port = 22
    protocol = "tcp"
    cidr_blocks = ["10.0.0.0/16"]
  }
}

resource "aws_internet_gateway" "example_gateway" {
  vpc_id = aws_vpc.example.id
}

resource "aws_route" "example_route" {
  route_table_id = aws_vpc.example.main_route_table_id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id = aws_internet_gateway.example_gateway.id
}
