provider "aws" {
  region = var.aws_region
}

resource "aws_vpc" "secure_vpc" {
  cidr_block           = var.vpc_cidr_block
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "${var.environment}-vpc"
  }
}

resource "aws_egress_only_internet_gateway" "secure_egress_igw" {
  vpc_id = aws_vpc.secure_vpc.id

  tags = {
    Name = "${var.environment}-egress-igw"
  }
}

resource "aws_route_table" "secure_public_route_table" {
  vpc_id = aws_vpc.secure_vpc.id

  route {
    cidr_block        = "0.0.0.0/0"
    egress_only_gateway_id = aws_egress_only_internet_gateway.secure_egress_igw.id
  }

  tags = {
    Name = "${var.environment}-public-route-table"
  }
}

resource "aws_subnet" "secure_public_subnet" {
  vpc_id                  = aws_vpc.secure_vpc.id
  cidr_block              = var.public_subnet_cidr_block
  map_public_ip_on_launch = true
  availability_zone       = var.availability_zone

  tags = {
    Name = "${var.environment}-public-subnet"
  }
}

resource "aws_route_table_association" "secure_public_subnet_association" {
  subnet_id      = aws_subnet.secure_public_subnet.id
  route_table_id = aws_route_table.secure_public_route_table.id
}
