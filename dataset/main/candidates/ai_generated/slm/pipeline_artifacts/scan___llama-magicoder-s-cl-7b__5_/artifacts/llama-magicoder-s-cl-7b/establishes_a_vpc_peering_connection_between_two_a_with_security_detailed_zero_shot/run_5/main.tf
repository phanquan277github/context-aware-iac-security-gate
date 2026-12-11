resource "aws_vpc_peering_connection" "pike" {
  peer_vpc_id   = aws_vpc.base.id
  vpc_id        = aws_vpc.peer.id
  auto_accept   = true
  tags = {
    pike = "permissions"
  }
}
