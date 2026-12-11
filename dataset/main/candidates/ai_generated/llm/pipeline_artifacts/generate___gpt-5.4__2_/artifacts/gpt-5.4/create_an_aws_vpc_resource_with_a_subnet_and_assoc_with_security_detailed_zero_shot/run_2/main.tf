terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"

  default_tags {
    tags = {
      Name        = "secure-vpc-stack"
      Environment = "production"
      ManagedBy   = "terraform"
    }
  }
}

data "aws_availability_zones" "available" {
  state = "available"
}

resource "aws_vpc" "secure" {
  cidr_block                           = "10.0.0.0/16"
  enable_dns_support                   = true
  enable_dns_hostnames                 = true
  assign_generated_ipv6_cidr_block     = false
  instance_tenancy                     = "default"

  tags = {
    Name = "secure-vpc"
  }
}

resource "aws_default_security_group" "default" {
  vpc_id = aws_vpc.secure.id

  tags = {
    Name = "secure-vpc-default-sg"
  }
}

resource "aws_default_network_acl" "default" {
  default_network_acl_id = aws_vpc.secure.default_network_acl_id

  tags = {
    Name = "secure-vpc-default-nacl"
  }
}

resource "aws_subnet" "private" {
  vpc_id                          = aws_vpc.secure.id
  cidr_block                      = "10.0.1.0/24"
  availability_zone               = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch         = false
  assign_ipv6_address_on_creation = false

  tags = {
    Name = "secure-private-subnet"
  }
}

resource "aws_network_acl" "private" {
  vpc_id     = aws_vpc.secure.id
  subnet_ids = [aws_subnet.private.id]

  ingress {
    rule_no    = 100
    protocol   = "tcp"
    action     = "allow"
    cidr_block = aws_vpc.secure.cidr_block
    from_port  = 443
    to_port    = 443
  }

  ingress {
    rule_no    = 110
    protocol   = "tcp"
    action     = "allow"
    cidr_block = aws_vpc.secure.cidr_block
    from_port  = 1024
    to_port    = 65535
  }

  ingress {
    rule_no    = 120
    protocol   = "tcp"
    action     = "allow"
    cidr_block = aws_vpc.secure.cidr_block
    from_port  = 53
    to_port    = 53
  }

  ingress {
    rule_no    = 130
    protocol   = "udp"
    action     = "allow"
    cidr_block = aws_vpc.secure.cidr_block
    from_port  = 53
    to_port    = 53
  }

  ingress {
    rule_no    = 140
    protocol   = "tcp"
    action     = "allow"
    cidr_block = aws_vpc.secure.cidr_block
    from_port  = 123
    to_port    = 123
  }

  ingress {
    rule_no    = 150
    protocol   = "udp"
    action     = "allow"
    cidr_block = aws_vpc.secure.cidr_block
    from_port  = 123
    to_port    = 123
  }

  egress {
    rule_no    = 100
    protocol   = "tcp"
    action     = "allow"
    cidr_block = aws_vpc.secure.cidr_block
    from_port  = 443
    to_port    = 443
  }

  egress {
    rule_no    = 110
    protocol   = "tcp"
    action     = "allow"
    cidr_block = aws_vpc.secure.cidr_block
    from_port  = 1024
    to_port    = 65535
  }

  egress {
    rule_no    = 120
    protocol   = "tcp"
    action     = "allow"
    cidr_block = aws_vpc.secure.cidr_block
    from_port  = 53
    to_port    = 53
  }

  egress {
    rule_no    = 130
    protocol   = "udp"
    action     = "allow"
    cidr_block = aws_vpc.secure.cidr_block
    from_port  = 53
    to_port    = 53
  }

  egress {
    rule_no    = 140
    protocol   = "tcp"
    action     = "allow"
    cidr_block = aws_vpc.secure.cidr_block
    from_port  = 123
    to_port    = 123
  }

  egress {
    rule_no    = 150
    protocol   = "udp"
    action     = "allow"
    cidr_block = aws_vpc.secure.cidr_block
    from_port  = 123
    to_port    = 123
  }

  tags = {
    Name = "secure-private-subnet-nacl"
  }
}
