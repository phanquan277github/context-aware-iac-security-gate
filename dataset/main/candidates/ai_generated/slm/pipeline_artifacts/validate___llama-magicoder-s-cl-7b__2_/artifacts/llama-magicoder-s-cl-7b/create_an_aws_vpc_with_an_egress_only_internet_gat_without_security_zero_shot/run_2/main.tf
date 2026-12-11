resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"

  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "example"
  }
}

resource "aws_egress_only_internet_gateway" "example" {
  vpc_id = aws_vpc.example.id
}

output "vpc_id" {
  value = aws_vpc.example.id
}

output "egress_only_internet_gateway_id" {
  value = aws_egress_only_internet_gateway.example.id
}
<|im_end|>
