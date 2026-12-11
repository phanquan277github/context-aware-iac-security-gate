provider "aws" {
  region = "us-west-2"
}

resource "aws_instance" "example" {
  ami           = "ami-09d2ac4a961d7d79a"
  instance_type = "t2.micro"
  subnet_id     = "subnet-12345678" # private subnet
  vpc_security_group_ids = [
    "sg-12345678"
  ]
  key_name = "example-key"

  tags = {
    Name = "Example instance"
  }
}

resource "aws_security_group" "example" {
  name        = "example"
  description = "Allow SSH inbound from 10.0.0.0/24"
  vpc_id      = "vpc-12345678"

  ingress {
    description = "SSH from 10.0.0.0/24"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["10.0.0.0/24"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "example"
  }
}
