provider "aws" {
  region     = "us-west-2"
  access_key = "myaccesskey"
  secret_key = "mysecretkey"
}

resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"

  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "example"
  }
}

resource "aws_subnet" "example" {
  vpc_id     = aws_vpc.example.id
  cidr_block = "10.0.1.0/24"

  tags = {
    Name = "example"
  }
}

resource "aws_network_acl" "example" {
  vpc_id     = aws_vpc.example.id
  subnet_id  = aws_subnet.example.id

  egress {
    rule_no    = 100
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
    protocol   = "-1"
  }

  ingress {
    rule_no    = 100
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 65535
    protocol   = "-1"
  }

  tags = {
    Name = "example"
  }
}
