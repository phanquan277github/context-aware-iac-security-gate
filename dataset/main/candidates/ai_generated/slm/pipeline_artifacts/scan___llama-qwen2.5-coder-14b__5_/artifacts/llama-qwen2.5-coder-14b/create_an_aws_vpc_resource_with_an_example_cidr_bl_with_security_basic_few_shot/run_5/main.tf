provider "aws" {
  region = "us-west-2"
}

resource "aws_vpc" "example_vpc" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true
  ipv6_cidr_block      = cidrsubnet("2001:db8:1234::/48", 8, 0)
  assign_generated_ipv6_cidr_block = true

  tags = {
    Name = "example-vpc"
  }
}

resource "aws_vpc_ipv6_cidr_block_association" "example_vpc_ipv6" {
  vpc_id            = aws_vpc.example_vpc.id
  ipv6_cidr_block   = aws_vpc.example_vpc.ipv6_cidr_block
  ipv6_ipam_pool_id = "" # Specify if using an IPAM pool
  ipv6_netmask_length = 64
}
