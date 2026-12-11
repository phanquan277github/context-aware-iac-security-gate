# Create the VPC peering connection
resource "aws_vpc_peering_connection" "pike" {
  vpc_id      = aws_vpc.base.id
  peer_vpc_id = aws_vpc.peer.id
  tags = {
    pike = "permissions"
  }
}
