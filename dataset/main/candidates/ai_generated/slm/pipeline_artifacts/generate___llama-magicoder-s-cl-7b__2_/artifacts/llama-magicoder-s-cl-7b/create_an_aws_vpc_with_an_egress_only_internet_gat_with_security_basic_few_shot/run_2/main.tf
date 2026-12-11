AWS VPC with Egress-Only Internet Gateway

resource "aws_vpc" "secure_vpc" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_egress_only_internet_gateway" "secure_gateway" {
  vpc_id = aws_vpc.secure_vpc.id
}

output "vpc_id" {
  value = aws_vpc.secure_vpc.id
}

output "gateway_id" {
  value = aws_egress_only_internet_gateway.secure_gateway.id
}
<|im_end|>
