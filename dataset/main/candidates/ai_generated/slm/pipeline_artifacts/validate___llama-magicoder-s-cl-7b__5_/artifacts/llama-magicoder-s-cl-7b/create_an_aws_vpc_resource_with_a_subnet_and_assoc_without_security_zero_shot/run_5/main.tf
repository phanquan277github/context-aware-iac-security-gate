provider "aws" {
  version = ">= 5.0"
  region  = "us-west-2"
}

variable "vpc_name" {
  type        = string
  description = "Name for the VPC"
  default     = "my-vpc"
}

variable "vpc_cidr" {
  type        = string
  description = "IP block for the VPC"
  default     = "10.1.0.0/16"
}

resource "aws_vpc" "my_vpc" {
  cidr_block = var.vpc_cidr
  tags = {
    Name = var.vpc_name
  }
}

resource "aws_subnet" "my_subnet" {
  vpc_id     = aws_vpc.my_vpc.id
  cidr_block = "10.1.0.0/24"
}

resource "aws_network_acl" "my_acl" {
  vpc_id     = aws_vpc.my_vpc.id
  subnet_id  = aws_subnet.my_subnet.id
  ingress {
    protocol   = "tcp"
    rule_no    = 1
    action     = "allow"
    cidr_block = "10.0.0.0/16"
    from_port  = 443
    to_port    = 443
  }
  egress {
    protocol   = "tcp"
    rule_no    = 1
    action     = "allow"
    cidr_block = "10.0.0.0/16"
    from_port  = 80
    to_port    = 80
  }
}

output "vpc_id" {
  value = aws_vpc.my_vpc.id
}

output "subnet_id" {
  value = aws_subnet.my_subnet.id
}

output "acl_id" {
  value = aws_network_acl.my_acl.id
}
<|im_end|>
