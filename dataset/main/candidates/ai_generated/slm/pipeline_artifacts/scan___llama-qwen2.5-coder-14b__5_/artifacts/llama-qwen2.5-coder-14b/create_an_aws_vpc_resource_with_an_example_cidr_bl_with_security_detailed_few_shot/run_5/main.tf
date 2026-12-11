provider "aws" {
  region = "us-west-2"
}

resource "aws_vpc" "example" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true
  enable_ipv6          = true
  ipv6_cidr_block      = "2001:db8::/48"

  tags = {
    Name = "example-vpc"
  }
}
