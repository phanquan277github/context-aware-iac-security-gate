resource "aws_vpc" "example" {
  cidr_block = "172.30.0.0/16"
}

resource "aws_subnet" "public_subnet" {
  cidr_block              = "172.30.1.0/24"
  vpc_id                  = aws_vpc.example.id
  map_public_ip_on_launch = true
}

resource "aws_subnet" "private_subnet" {
  cidr_block = "172.30.2.0/24"
  vpc_id     = aws_vpc.example.id
}

output "public_subnet_id" {
  value = aws_subnet.public_subnet.id
}

output "private_subnet_id" {
  value = aws_subnet.private_subnet.id
}
<|im_end|>
