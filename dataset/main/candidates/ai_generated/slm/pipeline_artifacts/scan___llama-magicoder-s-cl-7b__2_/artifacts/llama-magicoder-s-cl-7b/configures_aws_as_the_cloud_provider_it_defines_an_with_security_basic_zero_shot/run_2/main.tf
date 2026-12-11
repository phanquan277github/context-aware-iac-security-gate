# The VPC resource block
resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"

  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "example-vpc"
  }
}

# The subnet block
resource "aws_subnet" "example" {
  vpc_id     = aws_vpc.example.id
  cidr_block = "10.0.0.0/24"

  tags = {
    Name = "example-subnet"
  }
}

# The network acl block
resource "aws_network_acl" "example" {
  vpc_id     = aws_vpc.example.id
  subnet_id  = aws_subnet.example.id

  ingress {
    rule_no    = 100
    action      = "allow"
    cidr_block  = "10.3.0.0/18"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
  }

  egress {
    rule_no    = 100
    action      = "allow"
    cidr_block  = "10.3.0.0/18"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
  }

  tags = {
    Name = "example-network-acl"
  }
}
<|im_end|>
