provider "aws" {
  region = "us-west-2"
}

resource "aws_vpc" "example" {
  cidr_block           = "10.0.0.0/16"
  ipv6_cidr_block      = "2001:0db8:85a3::/64"
  enable_dns_hostnames = true
  enable_dns_support   = true
}
