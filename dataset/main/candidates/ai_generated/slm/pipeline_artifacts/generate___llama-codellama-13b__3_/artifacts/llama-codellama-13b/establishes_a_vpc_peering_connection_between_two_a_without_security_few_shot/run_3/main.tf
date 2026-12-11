resource "aws_vpc_peering_connection" "peer" {
  peer_owner_id = "123456789012"
  peer_vpc_id   = "vpc-12345678"
  vpc_id        = "vpc-abcd1234"
  auto_accept   = false
  tags          = {
    Name = "peer"
  }
}
