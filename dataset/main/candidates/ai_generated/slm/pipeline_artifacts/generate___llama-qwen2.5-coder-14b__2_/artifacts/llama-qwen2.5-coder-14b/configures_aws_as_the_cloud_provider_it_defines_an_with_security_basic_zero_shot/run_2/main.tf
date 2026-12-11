terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 4.0"
    }
  }
}

provider "aws" {
  region = "us-west-2"
}

resource "aws_vpc" "example_vpc" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "ExampleVPC"
  }
}

resource "aws_network_acl" "example_acl" {
  vpc_id = aws_vpc.example_vpc.id

  tags = {
    Name = "ExampleNetworkACL"
  }
}

resource "aws_network_acl_rule" "example_ingress_rule" {
  network_acl_id = aws_network_acl.example_acl.id
  rule_number    = 100
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "10.3.0.0/18"
  from_port      = 80
  to_port        = 80

  tags = {
    Name = "ExampleIngressRule"
  }
}

resource "aws_network_acl_rule" "example_egress_rule" {
  network_acl_id = aws_network_acl.example_acl.id
  rule_number    = 100
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "10.3.0.0/18"
  from_port      = 443
  to_port        = 443

  tags = {
    Name = "ExampleEgressRule"
  }
}
