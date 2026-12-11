# VPC with Internet Gateway
resource "aws_vpc" "default" {
  cidr_block = "10.0.0.0/16"

  tags = {
    Name = "Default VPC"
  }
}

# Internet Gateway
resource "aws_internet_gateway" "default" {
  vpc_id = aws_vpc.default.id

  tags = {
    Name = "Default Internet Gateway"
  }
}

# Route Table
resource "aws_route_table" "default" {
  vpc_id = aws_vpc.default.id

  route {
    cidr_block = "10.0.0.0/24"
    gateway_id = aws_internet_gateway.default.id
  }

  tags = {
    Name = "Default Route Table"
  }
}
