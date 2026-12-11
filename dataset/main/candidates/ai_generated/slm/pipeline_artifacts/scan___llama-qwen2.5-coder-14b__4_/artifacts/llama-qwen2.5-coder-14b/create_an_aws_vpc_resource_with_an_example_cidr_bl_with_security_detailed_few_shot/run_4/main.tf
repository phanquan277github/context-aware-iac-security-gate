provider "aws" {
  region = "us-west-2"
}

resource "aws_vpc" "example" {
  cidr_block           = "10.0.0.0/16"
  ipv6_cidr_block      = "2001:db8:1234::/56"
  enable_ipv6          = true
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags = {
    Name = "ExampleVPC"
  }
}
