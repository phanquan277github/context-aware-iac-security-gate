provider "aws" {
  region = "us-west-2"
  version = "~> 4.0"
}

resource "aws_vpc" "main" {
  cidr_block = "10.0.0.0/16"

  tags = {
    Name = "main"
  }
}

resource "aws_subnet" "main" {
  vpc_id     = aws_vpc.main.id
  cidr_block = "10.0.1.0/24"

  tags = {
    Name = "main"
  }
}

resource "aws_network_acl" "public" {
  vpc_id = aws_vpc.main.id

  egress {
    protocol    = "all"
    rule_no     = 100
    action      = "allow"
    cidr_block  = "0.0.0.0/0"
    from_port   = 0
    to_port     = 0
  }

  ingress {
    protocol    = "all"
    rule_no     = 100
    action      = "allow"
    cidr_block  = "0.0.0.0/0"
    from_port   = 0
    to_port     = 0
  }

  tags = {
    Name = "public"
  }
}

resource "aws_network_acl" "private" {
  vpc_id = aws_vpc.main.id

  egress {
    protocol    = "all"
    rule_no     = 100
    action      = "allow"
    cidr_block  = "10.0.1.0/24"
    from_port   = 0
    to_port     = 0
  }

  ingress {
    protocol    = "all"
    rule_no     = 100
    action      = "allow"
    cidr_block  = "10.0.1.0/24"
    from_port   = 0
    to_port     = 0
  }

  tags = {
    Name = "private"
  }
}
