provider "aws" {
  region = var.aws_region
}

resource "aws_vpc" "vpc" {
  cidr_block = var.vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support = true
  tags = {
    Name = "${var.environment}-vpc"
  }
}

resource "aws_subnet" "subnet" {
  vpc_id            = aws_vpc.vpc.id
  cidr_block        = var.subnet_cidr
  availability_zone = var.availability_zone

  tags = {
    Name = "${var.environment}-subnet"
  }
}

resource "aws_network_acl" "subnet_network_acl" {
  vpc_id     = aws_vpc.vpc.id
  subnet_ids = [aws_subnet.subnet.id]

  tags = {
    Name = "${var.environment}-subnet-network-acl"
  }

  ingress {
    from_port       = 8080
    to_port         = 8080
    rule_no         = 100
    action          = "allow"
    cidr_block      = "0.0.0.0/0"
    ipv6_cidr_block = ""
    protocol        = "tcp"
  }

  egress {
    from_port       = 8080
    to_port         = 8080
    rule_no         = 100
    action          = "allow"
    cidr_block      = "0.0.0.0/0"
    ipv6_cidr_block = ""
    protocol        = "tcp"
  }
}
