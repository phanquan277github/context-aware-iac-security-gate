resource "aws_vpc_peering_connection" "peer" {
  vpc_id      = aws_vpc.peer.id
  peer_vpc_id = aws_vpc.base.id
  peer_region = "eu-west-2"

  tags = {
    pike = "permissions"
  }
}
