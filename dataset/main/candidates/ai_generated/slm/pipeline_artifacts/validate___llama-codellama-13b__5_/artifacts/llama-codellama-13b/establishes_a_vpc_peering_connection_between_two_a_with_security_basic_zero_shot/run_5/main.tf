The VPC peering connection is established using the following code:

resource "aws_vpc_peering_connection" "pike" {
  vpc_id        = aws_vpc.base.id
  peer_vpc_id   = aws_vpc.peer.id
  peer_region   = var.aws_region
  auto_accept   = true
  tags          = {
    pike = "permissions"
  }
}

resource "aws_vpc_peering_connection_accepter" "peer" {
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
  auto_accept               = true
}
<|im_end|>
