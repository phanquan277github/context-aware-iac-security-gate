resource "aws_vpc" "example" {
  cidr_block = "10.10.0.0/16"
  tags = {
    Name = "example"
  }
}

resource "aws_subnet" "example" {
  cidr_block = "10.10.1.0/24"
  vpc_id = aws_vpc.example.id
  tags = {
    Name = "example"
  }
}

resource "aws_network_acl" "example" {
  vpc_id = aws_vpc.example.id
  subnet_ids = [aws_subnet.example.id]
  ingress {
    from_port = 80
    to_port = 80
    rule_no = 100
    action = "allow"
    protocol = "tcp"
    cidr_block = "0.0.0.0/0"
  }
  egress {
    from_port = 80
    to_port = 80
    rule_no = 100
    action = "allow"
    protocol = "tcp"
    cidr_block = "0.0.0.0/0"
  }
  tags = {
    Name = "example"
  }
}
