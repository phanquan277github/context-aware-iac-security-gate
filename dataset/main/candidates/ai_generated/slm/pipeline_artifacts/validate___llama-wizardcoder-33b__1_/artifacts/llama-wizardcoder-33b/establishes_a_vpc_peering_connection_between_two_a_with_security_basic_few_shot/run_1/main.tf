# Configure the AWS Provider
provider "aws" {
  region = "us-west-2"
}

# Create the VPC Peering Connection
resource "aws_vpc_peering_connection" "peer" {
  peer_vpc_id = "${aws_vpc.base.id}"
  vpc_id      = "${aws_vpc.peer.id}"

  auto_accept = true

  tags {
    Name = "pike"
    pike = "permissions"
  }
}

# Create the two VPCs
resource "aws_vpc" "base" {
  cidr_block = "10.1.0.0/24"

  enable_dns_support   = true
  enable_dns_hostnames = true
}

resource "aws_vpc" "peer" {
  cidr_block = "10.0.0.0/24"

  enable_dns_support   = true
  enable_dns_hostnames = true
}
