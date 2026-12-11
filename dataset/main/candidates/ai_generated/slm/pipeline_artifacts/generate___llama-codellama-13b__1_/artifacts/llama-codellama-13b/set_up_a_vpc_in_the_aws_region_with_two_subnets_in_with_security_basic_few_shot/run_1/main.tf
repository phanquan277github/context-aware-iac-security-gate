provider "aws" {
  region = "us-east-1"
}

resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_subnet" "example_public" {
  cidr_block              = "10.0.1.0/24"
  vpc_id                  = aws_vpc.example.id
  map_public_ip_on_launch = true
  availability_zone       = "us-east-1a"
}

resource "aws_subnet" "example_private" {
  cidr_block              = "10.0.2.0/24"
  vpc_id                  = aws_vpc.example.id
  map_public_ip_on_launch = false
  availability_zone       = "us-east-1b"
}

resource "aws_internet_gateway" "example" {
  vpc_id = aws_vpc.example.id
}

resource "aws_route_table" "example_public" {
  vpc_id = aws_vpc.example.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.example.id
  }
}

resource "aws_route_table_association" "example_public" {
  subnet_id      = aws_subnet.example_public.id
  route_table_id = aws_route_table.example_public.id
}

resource "aws_route_table_association" "example_private" {
  subnet_id      = aws_subnet.example_private.id
  route_table_id = aws_route_table.example_public.id
}

resource "aws_security_group" "example" {
  name        = "example"
  description = "Allow MySQL and PostgreSQL inbound traffic"
  vpc_id      = aws_vpc.example.id

  ingress {
    description = "TCP access from anywhere"
    from_port   = 3306
    to_port     = 3306
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "TCP access from anywhere"
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_db_subnet_group" "example" {
  name       = "example"
  subnet_ids = [aws_subnet.example_private.id, aws_subnet.example_public.id]

  tags = {
    Name = "Example DB subnet group"
  }
}
