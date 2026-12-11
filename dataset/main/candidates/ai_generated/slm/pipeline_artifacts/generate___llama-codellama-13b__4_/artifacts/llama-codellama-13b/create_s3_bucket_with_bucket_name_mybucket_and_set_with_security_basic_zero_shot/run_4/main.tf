provider "aws" {
  region = "us-west-2"
}

resource "aws_vpc" "example" {
  cidr_block = "10.10.0.0/16"
}

resource "aws_subnet" "private_subnets" {
  count = 4
  cidr_block = cidrsubnet("10.10.0.0/16", 4, count.index)
  vpc_id = aws_vpc.example.id
  map_public_ip_on_launch = false
}

resource "aws_subnet" "public_subnets" {
  count = 4
  cidr_block = cidrsubnet("10.10.16.0/20", 4, count.index)
  vpc_id = aws_vpc.example.id
  map_public_ip_on_launch = true
}

resource "aws_internet_gateway" "example" {
  vpc_id = aws_vpc.example.id
}

resource "aws_route_table" "public_subnets" {
  vpc_id = aws_vpc.example.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.example.id
  }
}

resource "aws_route_table_association" "public_subnets" {
  count = 4
  subnet_id = aws_subnet.public_subnets[count.index].id
  route_table_id = aws_route_table.public_subnets.id
}

resource "aws_eip" "nat_ips" {
  count = 2
  vpc = true
}

resource "aws_nat_gateway" "example" {
  count = 2
  allocation_id = aws_eip.nat_ips[count.index].id
  subnet_id = aws_subnet.public_subnets[count.index].id
}

resource "aws_instance" "example" {
  ami = "ami-0c55b159cbfafe1f0"
  instance_type = "t2.micro"
  vpc_security_group_ids = [aws_security_group.example.id]
  subnet_id = aws_subnet.private_subnets[0].id
  associate_public_ip_address = true
}

resource "aws_security_group" "example" {
  name = "example"
  vpc_id = aws_vpc.example.id
}

resource "aws_security_group_rule" "allow_all" {
  type = "ingress"
  from_port = 0
  to_port = 0
  protocol = "-1"
  cidr_blocks = ["0.0.0.0/0"]
  security_group_id = aws_security_group.example.id
}
