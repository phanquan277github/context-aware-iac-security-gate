# This is a sample VPC configuration with an Egress-Only Internet Gateway

provider "aws" {
  region  = "us-west-2"
  profile = "default"
}

resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_internet_gateway" "example" {
  vpc_id = aws_vpc.example.id
}

resource "aws_egress_only_internet_gateway" "example" {
  vpc_id = aws_vpc.example.id
}

# Egress-Only Internet Gateway cannot be attached to a non-default VPC
# However, the following line would still be valid Terraform code
#resource "aws_egress_only_internet_gateway" "example_attach" {
#  vpc_id = aws_vpc.example.id
#  depends_on = [aws_internet_gateway.example]
#}
<|im_end|>
```
