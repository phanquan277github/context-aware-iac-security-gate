resource "aws_vpc" "my-vpc" {
  cidr_block = "10.0.0.0/16"
  tags = {
    Name = "my-vpc"
  }
}

resource "aws_egress_only_internet_gateway" "my-vpc" {
  vpc_id = aws_vpc.my-vpc.id
}

output "vpc_id" {
  value = aws_vpc.my-vpc.id
}
<|im_end|>
