resource "aws_vpc" "example" {
  cidr_block         = "10.0.0.0/16"
  instance_tenancy   = "default"
  enable_dns_support = "true"
  enable_dns_hostnames = "true"
  enable_ipv6_cidr_blocks = "true"
  ipv6_cidr_block = "2001:db8::/59"
}
<|im_end|>

# This code creates an AWS VPC resource with an example CIDR block and IPv6 enabled.
# It only includes the necessary configuration for the problem.
