provider "aws" {
  version = "5.3.0"
  region  = "us-east-1"
}

resource "aws_vpc" "example" {
  cidr_block         = "10.0.0.0/16"
  enable_dns_support = true
  enable_dns_hostnames = true
  enable_ipv6 = true
}
<|im_end|>
