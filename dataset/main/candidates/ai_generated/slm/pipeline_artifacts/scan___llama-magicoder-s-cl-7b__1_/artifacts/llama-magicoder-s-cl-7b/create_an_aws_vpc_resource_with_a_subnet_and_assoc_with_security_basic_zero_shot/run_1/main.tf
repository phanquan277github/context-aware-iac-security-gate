provider "aws" {
  region = "us-west-2"
}

resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_subnet" "example" {
  vpc_id     = aws_vpc.example.id
  cidr_block = "10.0.0.0/24"
}

resource "aws_network_acl" "example" {
  vpc_id     = aws_vpc.example.id
  subnet_id  = aws_subnet.example.id
}

resource "aws_network_acl_rule" "outbound" {
  network_acl_id = aws_network_acl.example.id
  rule_number    = 1
  egress         = true
  action          = "allow"
  protocol       = "all"
  cidr_block      = "0.0.0.0/0"
}

resource "aws_network_acl_rule" "inbound" {
  network_acl_id = aws_network_acl.example.id
  rule_number    = 2
  egress         = false
  action          = "allow"
  protocol       = "all"
  cidr_block      = "0.0.0.0/0"
}
<|im_end|>
