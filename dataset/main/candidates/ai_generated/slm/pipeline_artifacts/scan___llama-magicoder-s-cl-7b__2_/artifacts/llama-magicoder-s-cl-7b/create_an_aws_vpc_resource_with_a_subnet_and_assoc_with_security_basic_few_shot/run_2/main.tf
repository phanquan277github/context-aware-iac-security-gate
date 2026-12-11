resource "aws_vpc" "my_vpc" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_subnet" "my_subnet" {
  vpc_id     = aws_vpc.my_vpc.id
  cidr_block = "10.0.0.0/24"
}

resource "aws_network_acl" "my_acl" {
  vpc_id     = aws_vpc.my_vpc.id
  subnet_id  = aws_subnet.my_subnet.id

  ingress {
    action          = "deny"
    cidr_block      = "0.0.0.0/0"
    from_port       = 0
    protocol        = "-1"
    rule_number     = 1
    rule_action     = "deny"
  }

  egress {
    action          = "deny"
    cidr_block      = "0.0.0.0/0"
    from_port       = 0
    protocol        = "-1"
    rule_number     = 1
    rule_action     = "deny"
  }

  tags = var.common_tags
}
