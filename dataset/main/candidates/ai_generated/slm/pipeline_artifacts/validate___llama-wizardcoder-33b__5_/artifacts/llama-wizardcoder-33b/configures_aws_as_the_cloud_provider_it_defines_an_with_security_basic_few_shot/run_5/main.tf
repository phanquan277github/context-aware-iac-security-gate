provider "aws" {
  region     = "us-west-2"
  access_key = "my-access-key"
  secret_key = "my-secret-key"
}

resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "main"
  }
}

resource "aws_network_acl" "main" {
  vpc_id = aws_vpc.main.id

  ingress {
    protocol    = "tcp"
    rule_no     = 100
    from_port   = 80
    to_port     = 80
    cidr_block  = "10.3.0.0/18"
    action      = "allow"
  }

  egress {
    protocol    = "tcp"
    rule_no     = 100
    from_port   = 443
    to_port     = 443
    cidr_block  = "10.3.0.0/18"
    action      = "allow"
  }

  tags = {
    Name = "main"
  }
}
