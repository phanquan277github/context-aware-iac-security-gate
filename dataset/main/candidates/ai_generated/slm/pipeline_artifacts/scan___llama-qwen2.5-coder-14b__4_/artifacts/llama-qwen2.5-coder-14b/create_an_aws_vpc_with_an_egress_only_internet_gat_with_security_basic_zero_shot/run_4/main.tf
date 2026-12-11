provider "aws" {
  region = "us-west-2"
  version = ">= 3.0"
}

resource "aws_vpc" "secure_vpc" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "SecureVPC"
  }
}

resource "aws_egress_only_internet_gateway" "secure_ego" {
  vpc_id = aws_vpc.secure_vpc.id

  tags = {
    Name = "SecureEgressOnlyGateway"
  }
}

resource "aws_subnet" "secure_private_subnet" {
  vpc_id            = aws_vpc.secure_vpc.id
  cidr_block        = "10.0.1.0/24"
  map_public_ip_on_launch = false

  tags = {
    Name = "SecurePrivateSubnet"
  }
}

resource "aws_route_table" "secure_private_route_table" {
  vpc_id = aws_vpc.secure_vpc.id

  route {
    cidr_block        = "0.0.0.0/0"
    egress_only_gateway_id = aws_egress_only_internet_gateway.secure_ego.id
  }

  tags = {
    Name = "SecurePrivateRouteTable"
  }
}

resource "aws_route_table_association" "secure_private_route_table_assoc" {
  subnet_id      = aws_subnet.secure_private_subnet.id
  route_table_id = aws_route_table.secure_private_route_table.id
}
