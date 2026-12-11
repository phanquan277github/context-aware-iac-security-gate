### AWS Provider Configuration
<|im_end|>
<|im_start|>terraform
provider "aws" {
  region = "us-east-1"
}

### VPC Peering
resource "aws_vpc_peering_connection" "pike" {
  vpc_id      = aws_vpc.peer.id
  peer_vpc_id = aws_vpc.base.id
  peer_region = "us-east-1"
  auto_accept = false

  tags = {
    Name       = "Pike"
    pike       = "permissions"
  }
}

### VPCs
resource "aws_vpc" "peer" {
  cidr_block = "10.0.0.0/24"
}

resource "aws_vpc" "base" {
  cidr_block = "10.1.0.0/24"
}
<|im_end|>
