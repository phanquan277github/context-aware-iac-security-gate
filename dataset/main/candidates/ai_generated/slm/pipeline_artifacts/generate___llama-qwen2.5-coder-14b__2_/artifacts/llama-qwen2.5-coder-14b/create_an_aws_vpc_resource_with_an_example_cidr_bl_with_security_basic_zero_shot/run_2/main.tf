provider "aws" {
  region = "us-west-2"
}

resource "aws_vpc" "example_vpc" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true
  ipv6_cidr_block      = cidrsubnet("2600:1f00:2110:1000::/56", 8, 0)
  ipv6_pool            = "amazon"

  tags = {
    Name = "ExampleVPC"
  }
}
