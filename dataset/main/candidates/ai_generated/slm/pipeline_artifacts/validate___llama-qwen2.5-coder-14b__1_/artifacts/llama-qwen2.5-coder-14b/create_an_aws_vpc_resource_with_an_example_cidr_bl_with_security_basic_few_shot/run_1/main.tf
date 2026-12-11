provider "aws" {
  region = var.region
}

resource "aws_vpc" "example_vpc" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true
  ipv6_cidr_block      = cidrsubnet(var.ipv6_block, 64, 0)
  ipv6_ipam_pool_id    = var.ipv6_ipam_pool_id
  ipv6_netmask_length  = 64

  tags = {
    Name = "${var.environment}-vpc"
  }
}
