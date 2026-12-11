provider "aws" {
  region = "us-west-2"
}

resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true
  ipv6_cidr_block_association {
    ipv6_cidr_block = cidrsubnet(data.aws_vpc_ipv6_cidr_block.example.cidr_block, 8, 1)
  }
}

data "aws_vpc_ipv6_cidr_block" "example" {
  ipv6_pool_id = "pool-xxxxxxxxxxxxxxxxx"
}
