# Terraform Code
provider "aws" {
  region  = "us-east-1"
  version = "~> 2.46"
}

resource "aws_vpc" "main" {
  cidr_block = "10.0.0.0/16"
  enable_dns_hostnames = true
}

resource "aws_subnet" "private" {
  vpc_id = aws_vpc.main.id
  cidr_block = "10.0.1.0/24"
}

resource "aws_network_acl" "private" {
  vpc_id = aws_vpc.main.id
  subnet_ids = [aws_subnet.private.id]
}

resource "aws_network_acl_rule" "inbound" {
  network_acl_id = aws_network_acl.private.id
  rule_number = 1
  egress = false
  protocol = "tcp"
  rule_action = "deny"
  cidr_block = "0.0.0.0/0"
  from_port = 0
  to_port = 65535
}

resource "aws_network_acl_rule" "outbound" {
  network_acl_id = aws_network_acl.private.id
  rule_number = 2
  egress = true
  protocol = "tcp"
  rule_action = "deny"
  cidr_block = "0.0.0.0/0"
  from_port = 0
  to_port = 65535
}
<|im_end|>
You can use `terraform plan` to see the changes and `terraform apply` to apply the changes.
