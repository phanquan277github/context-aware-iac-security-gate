provider "aws" {
  region = var.region
}

resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr_block
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(var.common_tags, { Name = "main-vpc" })
}

resource "aws_subnet" "db_subnet1" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.db_subnet1_cidr_block
  availability_zone       = var.availability_zone1
  map_public_ip_on_launch = false

  tags = merge(var.common_tags, { Name = "db-subnet-1" })
}

resource "aws_subnet" "db_subnet2" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.db_subnet2_cidr_block
  availability_zone       = var.availability_zone2
  map_public_ip_on_launch = false

  tags = merge(var.common_tags, { Name = "db-subnet-2" })
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = merge(var.common_tags, { Name = "main-igw" })
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = merge(var.common_tags, { Name = "public-rt" })
}

resource "aws_security_group" "db_sg" {
  name        = "${var.environment}-db-sg"
  description = "Security group for database tier"
  vpc_id      = aws_vpc.main.id

  ingress {
    description = "MySQL from anywhere"
    from_port   = 3306
    to_port     = 3306
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "PostgreSQL from anywhere"
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "All outbound traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(var.common_tags, { Name = "db-sg" })
}

resource "aws_db_subnet_group" "main" {
  name       = "${var.environment}-db-subnet-group"
  subnet_ids = [aws_subnet.db_subnet1.id, aws_subnet.db_subnet2.id]

  tags = merge(var.common_tags, { Name = "main-db-subnet-group" })
}
