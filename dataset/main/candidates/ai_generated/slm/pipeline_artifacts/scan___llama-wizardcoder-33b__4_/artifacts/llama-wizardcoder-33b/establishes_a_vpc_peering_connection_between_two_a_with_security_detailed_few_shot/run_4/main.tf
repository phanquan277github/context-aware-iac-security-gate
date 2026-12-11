provider "aws" {
  region  = "us-west-2"
}

resource "aws_vpc" "peer" {
  cidr_block       = "10.0.0.0/24"
  instance_tenancy = "default"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "peer"
  }
}

resource "aws_vpc" "base" {
  cidr_block       = "10.1.0.0/24"
  instance_tenancy = "default"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "base"
  }
}

resource "aws_vpc_peering_connection" "pike" {
  peer_vpc_id = aws_vpc.peer.id
  vpc_id     = aws_vpc.base.id
  auto_accept = true

  tags = {
    pike = "permissions"
  }
}
<|im_end|>
