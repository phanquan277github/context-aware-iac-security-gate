Create a AWS provider with AWS region

provider "aws" {
  region = "us-west-2"
}

Create a VPC resource with one public subnet and one private subnet

resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_subnet" "public" {
  vpc_id     = aws_vpc.example.id
  cidr_block = "10.0.1.0/24"
}

resource "aws_subnet" "private" {
  vpc_id     = aws_vpc.example.id
  cidr_block = "10.0.2.0/24"
}
<|im_end|>

Assistant will create a Terraform plan and apply it.
The plan and apply operations are not necessary if the assistant is used in the context of an Infrastructure as Code repository.
