resource "aws_vpc" "main" {
  cidr_block = "10.0.0.0/16"
  ipv6_cidr_block = "2001:db8::/64"
  enable_dns_support = true
  enable_dns_hostnames = true
}
