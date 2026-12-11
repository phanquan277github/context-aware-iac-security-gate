resource "aws_vpc" "example" {
  cidr_block          = "10.0.0.0/16"
  instance_tenancy    = "default"
  enable_dns_support  = true
  enable_dns_hostnames = true
  enable_ipv6          = true

  tags = {
    Name = "example"
  }
}
