# Create a VPC

resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
}

# Create a subnet
resource "aws_subnet" "example" {
  vpc_id     = aws_vpc.example.id
  cidr_block = "10.0.1.0/24"
}

# Create a network ACL to control ingress traffic
resource "aws_network_acl" "example" {
  vpc_id     = aws_vpc.example.id
  subnet_ids = [aws_subnet.example.id]
}

# Allow inbound traffic from anywhere on port 80
resource "aws_network_acl_rule" "allow_inbound_80" {
  network_acl_id = aws_network_acl.example.id
  rule_number    = 100
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 80
  to_port        = 80
}

# Create a network ACL to control egress traffic
resource "aws_network_acl" "egress" {
  vpc_id     = aws_vpc.example.id
  subnet_ids = [aws_subnet.example.id]
}

# Allow outbound traffic from anywhere on port 80
resource "aws_network_acl_rule" "allow_outbound_80" {
  network_acl_id = aws_network_acl.egress.id
  rule_number    = 100
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 80
  to_port        = 80
}
<|im_end|>
