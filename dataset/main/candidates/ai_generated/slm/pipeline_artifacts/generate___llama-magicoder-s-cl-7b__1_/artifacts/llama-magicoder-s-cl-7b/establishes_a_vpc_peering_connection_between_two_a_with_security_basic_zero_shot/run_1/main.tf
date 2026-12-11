resource "aws_vpc_peering_connection" "pike" {
  accepter {
    vpc_id         = aws_vpc.base.id
    vpc_owner_id   = aws_vpc.base.owner_id
    allow_remote_vpc_dns_resolution = true
  }
  requester {
    vpc_id         = aws_vpc.peer.id
    vpc_owner_id   = aws_vpc.peer.owner_id
  }
  tags = {
    pike = "permissions"
  }
}

resource "aws_vpc" "peer" {
  cidr_block = "10.0.0.0/24"
}

resource "aws_vpc" "base" {
  cidr_block = "10.1.0.0/24"
}
