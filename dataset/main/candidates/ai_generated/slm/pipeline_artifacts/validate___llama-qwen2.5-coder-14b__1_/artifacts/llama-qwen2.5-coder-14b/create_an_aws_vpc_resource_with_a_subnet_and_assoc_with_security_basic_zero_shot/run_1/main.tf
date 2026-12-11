provider "aws" {
  region = "us-west-2"
  version = ">= 4.0.0"
}

resource "aws_vpc" "main_vpc" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "MainVPC"
  }
}

resource "aws_subnet" "private_subnet" {
  vpc_id            = aws_vpc.main_vpc.id
  cidr_block        = "10.0.1.0/24"
  availability_zone = "us-west-2a"

  tags = {
    Name = "PrivateSubnet"
  }
}

resource "aws_network_acl" "private_nacl" {
  vpc_id = aws_vpc.main_vpc.id

  tags = {
    Name = "PrivateNetworkACL"
  }
}

resource "aws_network_acl_rule" "private_nacl_inbound" {
  network_acl_id = aws_network_acl.private_nacl.id
  rule_number    = 100
  egress         = false
  protocol       = "tcp"
  from_port      = 22
  to_port        = 22
  action         = "allow"
  cidr_block     = "0.0.0.0/0"

  tags = {
    Name = "PrivateInboundRule"
  }
}

resource "aws_network_acl_rule" "private_nacl_outbound" {
  network_acl_id = aws_network_acl.private_nacl.id
  rule_number    = 100
  egress         = true
  protocol       = "tcp"
  from_port      = 0
  to_port        = 0
  action         = "allow"
  cidr_block     = "0.0.0.0/0"

  tags = {
    Name = "PrivateOutboundRule"
  }
}

resource "aws_network_acl_association" "private_nacl_association" {
  network_acl_id = aws_network_acl.private_nacl.id
  subnet_id      = aws_subnet.private_subnet.id
}
