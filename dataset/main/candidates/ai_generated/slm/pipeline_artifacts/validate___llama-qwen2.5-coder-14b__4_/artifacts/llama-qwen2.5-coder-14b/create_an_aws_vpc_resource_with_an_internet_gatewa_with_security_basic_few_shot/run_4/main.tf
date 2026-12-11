provider "aws" {
  region = var.region
}

resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "${var.environment}-vpc"
  }
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${var.environment}-igw"
  }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = {
    Name = "${var.environment}-public-rt"
  }
}

resource "aws_route_table_association" "public_a" {
  subnet_id      = var.public_subnet_id
  route_table_id = aws_route_table.public.id
}

resource "aws_subnet" "public" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = var.public_subnet_cidr
  map_public_ip_on_launch = true

  tags = {
    Name = "${var.environment}-public-subnet"
  }
}

resource "aws_route_table" "custom" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = var.custom_cidr
    gateway_id = aws_internet_gateway.main.id
  }

  tags = {
    Name = "${var.environment}-custom-rt"
  }
}

resource "aws_route_table_association" "custom_a" {
  subnet_id      = var.custom_subnet_id
  route_table_id = aws_route_table.custom.id
}

resource "aws_subnet" "custom" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = var.custom_subnet_cidr
  map_public_ip_on_launch = false

  tags = {
    Name = "${var.environment}-custom-subnet"
  }
}
