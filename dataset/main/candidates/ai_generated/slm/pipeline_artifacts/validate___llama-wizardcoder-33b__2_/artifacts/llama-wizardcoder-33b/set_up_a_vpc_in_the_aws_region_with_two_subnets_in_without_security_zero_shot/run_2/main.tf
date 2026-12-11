provider "aws" {
  region     = "us-west-2"
  version    = ">= 5.0"
}

variable "vpc_cidr_block" {
  description = "CIDR block for VPC"
  default     = "10.0.0.0/16"
}

variable "public_subnet_1_cidr" {
  description = "CIDR block for public subnet 1"
  default     = "10.0.1.0/24"
}

variable "public_subnet_2_cidr" {
  description = "CIDR block for public subnet 2"
  default     = "10.0.2.0/24"
}

variable "availability_zones" {
  description = "Availability zones for subnets"
  default     = ["us-west-2a", "us-west-2b"]
}

resource "aws_vpc" "example" {
  cidr_block = var.vpc_cidr_block
  enable_dns_support   = true
  enable_dns_hostnames = true
}

resource "aws_internet_gateway" "example" {
  vpc_id = aws_vpc.example.id
}

resource "aws_subnet" "example" {
  for_each = toset(var.availability_zones)

  vpc_id            = aws_vpc.example.id
  cidr_block        = var.public_subnet_1_cidr
  availability_zone = each.value
}

resource "aws_subnet" "example2" {
  for_each = toset(var.availability_zones)

  vpc_id            = aws_vpc.example.id
  cidr_block        = var.public_subnet_2_cidr
  availability_zone = each.value
}

resource "aws_route_table" "example" {
  vpc_id = aws_vpc.example.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.example.id
  }

  tags = {
    Name = "example"
  }
}

resource "aws_security_group" "example" {
  name        = "example"
  description = "Allow MySQL/PostgreSQL"
  vpc_id      = aws_vpc.example.id

  ingress {
    from_port   = 3306
    to_port     = 3306
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "example"
  }
}

resource "aws_db_subnet_group" "example" {
  name       = "example"
  subnet_ids = [aws_subnet.example[0].id, aws_subnet.example2[0].id]

  tags = {
    Name = "example"
  }
}
