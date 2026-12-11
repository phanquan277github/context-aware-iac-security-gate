provider "aws" {
  region = var.region
}

resource "aws_vpc" "secure_vpc" {
  cidr_block           = var.vpc_cidr_block
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = var.common_tags
}

resource "aws_internet_gateway" "internet_gateway" {
  vpc_id = aws_vpc.secure_vpc.id

  tags = var.common_tags
}

resource "aws_egress_only_internet_gateway" "egress_only_internet_gateway" {
  vpc_id = aws_vpc.secure_vpc.id

  tags = var.common_tags
}

resource "aws_eip" "egress_only_eip" {
  vpc = true

  tags = var.common_tags
}

resource "aws_nat_gateway" "nat_gateway" {
  allocation_id = aws_eip.egress_only_eip.id
  subnet_id     = var.public_subnet_id
  depends_on    = [aws_internet_gateway.internet_gateway]

  tags = var.common_tags
}

resource "aws_subnet" "private_subnet" {
  vpc_id               = aws_vpc.secure_vpc.id
  cidr_block           = var.private_subnet_cidr
  map_public_ip_on_launch = false

  tags = var.common_tags
}

resource "aws_route_table" "private_route_table" {
  vpc_id = aws_vpc.secure_vpc.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_egress_only_internet_gateway.egress_only_internet_gateway.id
  }

  tags = var.common_tags
}

resource "aws_route_table_association" "private_subnet_route_table_assoc" {
  subnet_id      = aws_subnet.private_subnet.id
  route_table_id = aws_route_table.private_route_table.id
}

resource "aws_security_group" "private_sg" {
  name        = "${var.environment}-private-sg"
  description = "Security group for private tier"
  vpc_id      = aws_vpc.secure_vpc.id

  ingress {
    description = "Allow all internal traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = [var.vpc_cidr_block]
  }

  egress {
    description = "Allow HTTPS to AWS services"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = var.common_tags
}
