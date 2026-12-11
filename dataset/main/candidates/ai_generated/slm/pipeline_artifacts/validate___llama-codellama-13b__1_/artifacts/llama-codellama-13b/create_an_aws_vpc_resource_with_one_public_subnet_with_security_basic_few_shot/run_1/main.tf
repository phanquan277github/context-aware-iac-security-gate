resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"

  tags = {
    Name = "example"
  }
}

resource "aws_subnet" "public" {
  cidr_block              = "10.0.1.0/24"
  vpc_id                  = aws_vpc.example.id
  map_public_ip_on_launch = true
  availability_zone       = "us-west-2a"
}

resource "aws_subnet" "private" {
  cidr_block              = "10.0.2.0/24"
  vpc_id                  = aws_vpc.example.id
  map_public_ip_on_launch = false
  availability_zone       = "us-west-2b"
}
