resource "aws_vpc_peering_connection" "pike" {
  peer_vpc_id   = aws_vpc.base.id
  vpc_id        = aws_vpc.peer.id
  peer_owner_id = data.aws_caller_identity.current.account_id
  tags = {
    Name = "Pike"
    pike = "permissions"
  }
}

resource "aws_vpc" "peer" {
  cidr_block = "10.0.0.0/24"
  tags = {
    Name = "Peer VPC"
  }
}

resource "aws_vpc" "base" {
  cidr_block = "10.1.0.0/24"
  tags = {
    Name = "Base VPC"
  }
}
<|im_end|>
