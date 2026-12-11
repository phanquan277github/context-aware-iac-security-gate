{
  provider "aws" {
    region = "ap-southeast-2"
  }

  resource "aws_vpc" "example" {
    cidr_block = "10.0.0.0/16"
    tags = {
      Name = "example_vpc"
    }
  }

  resource "aws_network_acl" "example" {
    vpc_id = aws_vpc.example.id
    subnet_ids = aws_subnet.example.id
    egress {
      rule_no = 100
      action = "allow"
      cidr_block = "10.3.0.0/18"
      from_port = 443
      to_port = 443
      protocol = "tcp"
    }
    ingress {
      rule_no = 100
      action = "allow"
      cidr_block = "10.3.0.0/18"
      from_port = 80
      to_port = 80
      protocol = "tcp"
    }
  }

  resource "aws_subnet" "example" {
    vpc_id = aws_vpc.example.id
    cidr_block = "10.0.1.0/24"
    availability_zone = "ap-southeast-2a"
    tags = {
      Name = "example_subnet"
    }
  }

  output "vpc_id" {
    value = aws_vpc.example.id
  }
}
<|im_end|>
