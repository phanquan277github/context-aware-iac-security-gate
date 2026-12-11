resource "aws_network_acl" "this" {
  vpc_id = aws_vpc.this.id
}

resource "aws_network_acl_rule" "ingress" {
  network_acl_id = aws_network_acl.this.id
  rule_number = 100
  egress = false
  protocol = "tcp"
  rule_action = "allow"
  cidr_block = "10.3.0.0/18"
  from_port = 80
  to_port = 80
}

resource "aws_network_acl_rule" "egress" {
  network_acl_id = aws_network_acl.this.id
  rule_number = 101
  egress = true
  protocol = "tcp"
  rule_action = "allow"
  cidr_block = "10.3.0.0/18"
  from_port = 443
  to_port = 443
}
