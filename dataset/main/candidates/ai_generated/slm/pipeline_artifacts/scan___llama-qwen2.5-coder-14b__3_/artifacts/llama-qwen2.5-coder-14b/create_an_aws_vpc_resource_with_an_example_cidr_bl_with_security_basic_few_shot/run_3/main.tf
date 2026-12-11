provider "aws" {
  region = "us-west-2"
}

resource "aws_vpc" "example_vpc" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true
  ipv6_cidr_block      = cidrsubnet("2001:db8::/32", 8, 1)
  enable_ipv6          = true

  tags = {
    Name = "ExampleVPC"
  }
}
