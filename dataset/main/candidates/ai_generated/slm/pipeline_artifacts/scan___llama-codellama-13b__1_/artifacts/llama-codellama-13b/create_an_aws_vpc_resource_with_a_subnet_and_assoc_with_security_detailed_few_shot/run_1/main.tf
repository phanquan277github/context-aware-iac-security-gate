provider "aws" {
  region = "us-east-1"
}

resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_subnet" "example" {
  cidr_block = "10.0.0.0/24"
  vpc_id     = aws_vpc.example.id
}

resource "aws_network_acl" "example" {
  vpc_id     = aws_vpc.example.id
  subnet_ids = [aws_subnet.example.id]
  ingress {
    protocol   = "tcp"
    rule_no    = 200
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 443
    to_port    = 443
  }
  egress {
    protocol   = "tcp"
    rule_no    = 300
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 80
    to_port    = 80
  }
}

resource "aws_security_group" "example" {
  vpc_id = aws_vpc.example.id
  ingress {
    protocol  = "tcp"
    from_port = 443
    to_port   = 443
  }
  egress {
    protocol    = "tcp"
    from_port   = 80
    to_port     = 80
    cidr_blocks = ["0.0.0.0/0"]
  }
}
