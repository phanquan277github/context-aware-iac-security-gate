# Create a new VPC
resource "aws_vpc" "main" {
  cidr_block = "10.0.0.0/16"
  tags = {
    Name = "main"
  }
}

# Create a new subnet
resource "aws_subnet" "subnet" {
  vpc_id = aws_vpc.main.id
  cidr_block = "10.0.1.0/24"
  tags = {
    Name = "subnet"
  }
}

# Create a new network ACL
resource "aws_network_acl" "acl" {
  vpc_id = aws_vpc.main.id
  subnet_ids = [aws_subnet.subnet.id]
  tags = {
    Name = "acl"
  }
}
