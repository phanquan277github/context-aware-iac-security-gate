provider "aws" {
  region = "us-west-2"
}

resource "aws_vpc" "main" {
  cidr_block = "10.0.0.0/16"

  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "main-vpc"
  }
}

resource "aws_network_acl" "main" {
  vpc_id = aws_vpc.main.id

  egress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    rule_action = "allow"
    cidr_block  = "10.3.0.0/18"
    rule_number = 200
  }

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    rule_action = "allow"
    cidr_block  = "10.3.0.0/18"
    rule_number = 100
  }

  tags = {
    Name = "main-nacl"
  }
}
