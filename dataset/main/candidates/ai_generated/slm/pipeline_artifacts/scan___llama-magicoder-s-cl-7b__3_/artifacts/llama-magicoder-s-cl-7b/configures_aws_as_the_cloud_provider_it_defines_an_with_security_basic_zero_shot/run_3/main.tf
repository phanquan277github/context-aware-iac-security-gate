provider "aws" {
  region = "your_region"
  access_key = "your_access_key"
  secret_key = "your_secret_key"
}

resource "aws_vpc" "vpc" {
  cidr_block = "10.0.0.0/16"
  tags {
    Name = "Your VPC Name"
  }
}

resource "aws_security_group" "sg" {
  vpc_id = "${aws_vpc.vpc.id}"
  ingress {
    from_port = 80
    to_port = 80
    protocol = "tcp"
    cidr_blocks = ["10.3.0.0/18"]
  }
  egress {
    from_port = 443
    to_port = 443
    protocol = "tcp"
    cidr_blocks = ["10.3.0.0/18"]
  }
  tags {
    Name = "Your security group name"
  }
}
