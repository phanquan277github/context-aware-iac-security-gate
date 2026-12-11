provider "aws" {
  region = "us-west-2"
}

resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "main-vpc"
  }
}

resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.0/24"
  map_public_ip_on_launch = true

  tags = {
    Name = "public-subnet"
  }
}

resource "aws_subnet" "private" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.2.0/24"
  map_public_ip_on_launch = false

  tags = {
    Name = "private-subnet"
  }
}

resource "aws_internet_gateway" "gw" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "main-igw"
  }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.gw.id
  }

  tags = {
    Name = "public-rt"
  }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

resource "aws_security_group" "public_sg" {
  name        = "public-sg"
  description = "Allow all inbound traffic"
  vpc_id      = aws_vpc.main.id

  ingress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "public-sg"
  }
}

resource "aws_security_group" "private_sg" {
  name        = "private-sg"
  description = "Allow SSH and ICMP inbound traffic"
  vpc_id      = aws_vpc.main.id

  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 0
    to_port     = 0
    protocol    = "icmp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "private-sg"
  }
}

resource "aws_network_acl" "public_acl" {
  vpc_id = aws_vpc.main.id

  ingress {
    rule_number   = 100
    action        = "allow"
    protocol      = "tcp"
    from_port     = 22
    to_port       = 22
    cidr_block    = "0.0.0.0/0"
    egress        = false
  }

  egress {
    rule_number   = 100
    action        = "allow"
    protocol      = "-1"
    from_port     = 0
    to_port       = 0
    cidr_block    = "0.0.0.0/0"
    egress        = true
  }

  tags = {
    Name = "public-acl"
  }
}

resource "aws_network_acl" "private_acl" {
  vpc_id = aws_vpc.main.id

  ingress {
    rule_number   = 100
    action        = "allow"
    protocol      = "tcp"
    from_port     = 22
    to_port       = 22
    cidr_block    = "0.0.0.0/0"
    egress        = false
  }

  egress {
    rule_number   = 100
    action        = "allow"
    protocol      = "-1"
    from_port     = 0
    to_port       = 0
    cidr_block    = "0.0.0.0/0"
    egress        = true
  }

  tags = {
    Name = "private-acl"
  }
}

resource "aws_network_acl_association" "public" {
  network_acl_id = aws_network_acl.public_acl.id
  subnet_id      = aws_subnet.public.id
}

resource "aws_network_acl_association" "private" {
  network_acl_id = aws_network_acl.private_acl.id
  subnet_id      = aws_subnet.private.id
}
