resource "aws_vpc" "this" {
  cidr_block           = "10.0.0.0/16"
  instance_tenancy     = "default"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "my-vpc"
  }
}

resource "aws_subnet" "this" {
  cidr_block = "10.0.1.0/24"
  vpc_id     = aws_vpc.this.id

  tags = {
    Name = "my-subnet"
  }
}

resource "aws_network_acl" "in" {
  vpc_id     = aws_vpc.this.id
  subnet_ids = [aws_subnet.this.id]

  ingress {
    from_port   = 0
    to_port     = 0
    rule_no     = 100
    action      = "allow"
    protocol    = "all"
    cidr_block  = "10.0.1.0/24"
    ipv6_cidr_block = null
    icmp_type  = -1
    icmp_code  = -1
  }

  egress {
    from_port   = 0
    to_port     = 0
    rule_no     = 100
    action      = "allow"
    protocol    = "all"
    cidr_block  = "10.0.1.0/24"
    ipv6_cidr_block = null
    icmp_type  = -1
    icmp_code  = -1
  }

  tags = {
    Name = "my-subnet-inbound-nacl"
  }
}

resource "aws_network_acl" "out" {
  vpc_id     = aws_vpc.this.id
  subnet_ids = [aws_subnet.this.id]

  ingress {
    from_port   = 0
    to_port     = 0
    rule_no     = 100
    action      = "allow"
    protocol    = "all"
    cidr_block  = "0.0.0.0/0"
    ipv6_cidr_block = null
    icmp_type  = -1
    icmp_code  = -1
  }

  egress {
    from_port   = 0
    to_port     = 0
    rule_no     = 100
    action      = "allow"
    protocol    = "all"
    cidr_block  = "0.0.0.0/0"
    ipv6_cidr_block = null
    icmp_type  = -1
    icmp_code  = -1
  }

  tags = {
    Name = "my-subnet-outbound-nacl"
  }
}

provider "aws" {
  region = "us-east-1"
}
