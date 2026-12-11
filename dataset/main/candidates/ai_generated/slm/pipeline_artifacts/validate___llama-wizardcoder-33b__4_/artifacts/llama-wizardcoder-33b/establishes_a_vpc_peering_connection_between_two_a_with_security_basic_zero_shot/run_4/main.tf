# Configure the AWS Provider
provider "aws" {
  region     = "us-west-2"
  access_key = "my-access-key"
  secret_key = "my-secret-key"
}

# Create Base VPC
resource "aws_vpc" "base" {
  cidr_block = "10.1.0.0/24"
  enable_dns_hostnames = true
  enable_dns_support = true

  tags = {
    Name = "base"
  }
}

# Create Peer VPC
resource "aws_vpc" "peer" {
  cidr_block = "10.0.0.0/24"
  enable_dns_hostnames = true
  enable_dns_support = true

  tags = {
    Name = "peer"
  }
}

# Create VPC Peering Connection
resource "aws_vpc_peering_connection" "pike" {
  peer_vpc_id = aws_vpc.peer.id
  vpc_id     = aws_vpc.base.id
  auto_accept = true

  tags = {
    Name = "pike"
    pike = "permissions"
  }
}
