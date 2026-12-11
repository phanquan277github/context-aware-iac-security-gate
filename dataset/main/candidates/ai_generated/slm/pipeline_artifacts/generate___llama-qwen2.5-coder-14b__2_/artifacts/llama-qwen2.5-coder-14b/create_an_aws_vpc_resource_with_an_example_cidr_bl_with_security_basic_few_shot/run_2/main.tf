provider "aws" {
  region = var.aws_region
}

resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true
  ipv6_cidr_block      = "2001:db8:1234:ffff::/64"
  tags = {
    Name = "${var.environment}-vpc"
  }
}
