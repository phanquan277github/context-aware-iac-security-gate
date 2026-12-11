provider "aws" {
  region = var.region
}

resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = var.common_tags
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = var.common_tags
}

resource "aws_route_table" "main" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = var.public_cidr
    gateway_id = aws_internet_gateway.main.id
  }

  tags = var.common_tags
}

resource "aws_route_table_association" "main" {
  subnet_id      = var.public_subnet_id
  route_table_id = aws_route_table.main.id
}
