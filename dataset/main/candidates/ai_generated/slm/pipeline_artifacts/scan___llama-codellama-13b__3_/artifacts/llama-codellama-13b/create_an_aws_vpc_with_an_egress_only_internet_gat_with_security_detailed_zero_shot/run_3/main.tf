AWS VPC

resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
  assign_generated_ipv6_cidr_block = true

  tags = {
    Name = "example"
  }
}

# Internet Gateway for Egress-Only
resource "aws_egress_only_internet_gateway" "example" {
  vpc_id = aws_vpc.example.id
}

# Egress-Only Route Table
resource "aws_route_table" "example" {
  vpc_id = aws_vpc.example.id

  tags = {
    Name = "example"
  }
}

# Egress-Only Route
resource "aws_route" "example" {
  route_table_id            = aws_route_table.example.id
  destination_ipv6_cidr_block = "::/0"
  egress_only_gateway_id    = aws_egress_only_internet_gateway.example.id
}

# Egress-Only Route Table Association
resource "aws_route_table_association" "example" {
  subnet_id      = aws_subnet.example.id
  route_table_id = aws_route_table.example.id
}

# Subnet
resource "aws_subnet" "example" {
  vpc_id     = aws_vpc.example.id
  cidr_block = "10.0.1.0/24"
  ipv6_cidr_block = "2001:cdba::/64"

  tags = {
    Name = "example"
  }
}
<|im_end|>
