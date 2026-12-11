resource "aws_network_acl" "my_acl" {
  vpc_id = aws_vpc.my_vpc.id
  tags = {
    Name = "my-network-acl"
  }

  ingress {
    from_port   = 0
    to_port     = 65535
    rule_no     = 100
    action      = "allow"
    protocol    = "tcp"
    cidr_block  = "10.0.1.0/24"
  }

  egress {
    from_port   = 0
    to_port     = 65535
    rule_no     = 101
    action      = "allow"
    protocol    = "tcp"
    cidr_block  = "10.0.1.0/24"
  }
}
