terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

resource "aws_vpc" "main" {
  cidr_block       = "10.0.0.0/16"
  instance_tenancy = "default"

  tags = {
    Name = "main"
  }
}

resource "aws_subnet" "main" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.1.0/24"
  availability_zone = "us-east-1a"

  tags = {
    Name = "main"
  }
}

resource "aws_network_acl" "acl_public" {
  vpc_id = aws_vpc.main.id

  ingress {
    protocol   = "all"
    rule_no    = 100
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port   = 0
    to_port     = 65535
  }

  egress {
    protocol   = "all"
    rule_no    = 100
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port   = 0
    to_port     = 65535
  }

  tags = {
    Name = "main-public"
  }
}

resource "aws_network_acl" "acl_private" {
  vpc_id = aws_vpc.main.id

  ingress {
    protocol   = "all"
    rule_no    = 100
    action     = "allow"
    cidr_block = "10.0.0.0/16"
    from_port   = 0
    to_port     = 65535
  }

  egress {
    protocol   = "all"
    rule_no    = 100
    action     = "allow"
    cidr_block = "10.0.0.0/16"
    from_port   = 0
    to_port     = 65535
  }

  tags = {
    Name = "main-private"
  }
}
