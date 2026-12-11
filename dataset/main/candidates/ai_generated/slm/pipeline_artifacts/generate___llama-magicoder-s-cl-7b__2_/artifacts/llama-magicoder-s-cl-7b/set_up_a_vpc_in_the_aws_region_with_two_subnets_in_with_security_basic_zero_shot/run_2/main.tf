# Terraform code to create a VPC

provider "aws" {
  version = "3.78.0"
  region  = "us-east-1"
}

resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_subnet" "example" {
  count = 2

  vpc_id     = aws_vpc.example.id
  cidr_block = ["10.0.1.0/24", "10.0.2.0/24"]
  availability_zone = element(["us-east-1a", "us-east-1b"], count.index)
}

resource "aws_internet_gateway" "example" {
  vpc_id = aws_vpc.example.id
}

resource "aws_route_table" "example" {
  vpc_id = aws_vpc.example.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.example.id
  }
}

resource "aws_route_table_association" "example" {
  count = 2

  subnet_id      = aws_subnet.example.*.id[count.index]
  route_table_id = aws_route_table.example.id
}

resource "aws_db_subnet_group" "example" {
  name       = "main"
  subnet_ids = aws_subnet.example.*.id

  tags = {
    Name = "main"
  }
}
<|im_end|>
```
