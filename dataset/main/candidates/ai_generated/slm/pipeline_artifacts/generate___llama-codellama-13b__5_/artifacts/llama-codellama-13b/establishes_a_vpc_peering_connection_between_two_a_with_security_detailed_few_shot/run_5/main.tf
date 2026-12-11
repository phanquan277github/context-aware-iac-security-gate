The following is an example of a resource-level configuration for a VPC peering connection.
<|im_end|>
<|im_start|>system

resource "aws_vpc_peering_connection" "example" {
  vpc_id        = aws_vpc.peer.id
  peer_vpc_id   = aws_vpc.base.id
  peer_owner_id = data.aws_caller_identity.current.account_id
  peer_region   = data.aws_region.current.name
  auto_accept   = false

  tags = {
    pike = "permissions"
  }
}

resource "aws_vpc_peering_connection_accepter" "example" {
  vpc_peering_connection_id = aws_vpc_peering_connection.example.id
  auto_accept               = true
}
<|im_end|>
<|im_start|>assistant

The following is an example of a data-level configuration for a VPC peering connection.
<|im_end|>
<|im_start|>system

data "aws_vpc_peering_connection" "example" {
  id    = aws_vpc_peering_connection.example.id
  tags = {
    pike = "permissions"
  }
}
<|im_end|>
<|im_start|>im_start|>assistant

The following is an example of a resource-level configuration for a VPC peering connection.
<|im_end|>
<|im_start|>system

resource "aws_vpc_peering_connection" "example" {
  vpc_id        = aws_vpc.peer.id
  peer_vpc_id   = aws_vpc.base.id
  peer_owner_id = data.aws_caller_identity.current.account_id
  peer_region   = data.aws_region.current.name
  auto_accept   = false

  tags = {
    pike = "permissions"
  }
}

resource "aws_vpc_peering_connection_accepter" "example" {
  vpc_peering_connection_id = aws_vpc_peering_connection.example.id
  auto_accept               = true
}
<|im_end|>
<|im_start|>assistant

The following is an example of a data-level configuration for a VPC peering connection.
<|im_end|>
<|im_start|>system

data "aws_vpc_peering_connection" "example" {
  id    = aws_vpc_peering_connection.example.id
  tags = {
    pike = "permissions"
  }
}
<|im_end|>
<|im_start|>user

The following is an example of a resource-level configuration for a VPC peering connection.
<|im_end|>
<|im_start|>assistant

The following is an example of a data-level configuration for a VPC peering connection.
<|im_end|>
<|im_start|>system

data "aws_vpc_peering_connection" "example" {
  id    = aws_vpc_peering_connection.example.id
  tags = {
    pike = "permissions"
  }
}
<|im_end|>
<|im_start|>assistant

The following is an example of a data-level configuration for a VPC peering connection.
<|im_end|>
<|im_start|>system

data "aws_vpc_peering_connection" "example" {
  id    = aws_vpc_peering_connection.example.id
  tags = {
    pike = "permissions"
  }
}
<|im_end|>
