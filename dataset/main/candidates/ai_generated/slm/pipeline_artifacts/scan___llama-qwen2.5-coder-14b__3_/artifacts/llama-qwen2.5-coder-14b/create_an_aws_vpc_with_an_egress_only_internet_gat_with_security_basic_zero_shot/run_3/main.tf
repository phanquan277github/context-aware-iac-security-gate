provider "aws" {
  region = "us-west-2"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 4.0"
    }
  }
}

resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "main-vpc"
  }
}

resource "aws_internet_gateway" "egress_only" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "egress-only-internet-gateway"
  }
}

resource "aws_eip" "egress_only" {
  vpc                       = true
  associate_with_private_ip = true
  network_interface         = aws_internet_gateway.egress_only.id

  tags = {
    Name = "egress-only-ip"
  }
}
