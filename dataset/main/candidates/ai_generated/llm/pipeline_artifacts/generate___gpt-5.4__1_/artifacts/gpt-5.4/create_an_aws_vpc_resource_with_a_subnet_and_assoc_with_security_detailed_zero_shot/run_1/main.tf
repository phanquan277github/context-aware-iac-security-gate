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

  default_tags {
    tags = {
      Environment = "prod"
      ManagedBy   = "terraform"
      Project     = "secure-vpc"
    }
  }
}

data "aws_availability_zones" "available" {
  state = "available"
}

resource "aws_vpc" "secure" {
  cidr_block                           = "10.0.0.0/16"
  enable_dns_support                   = true
  enable_dns_hostnames                 = true
  assign_generated_ipv6_cidr_block     = false
  instance_tenancy                     = "default"
  enable_network_address_usage_metrics = true

  tags = {
    Name = "secure-vpc"
  }
}

resource "aws_default_security_group" "default" {
  vpc_id = aws_vpc.secure.id

  tags = {
    Name = "secure-vpc-default-sg"
  }
}

resource "aws_subnet" "private" {
  vpc_id                          = aws_vpc.secure.id
  cidr_block                      = "10.0.1.0/24"
  availability_zone               = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch         = false
  private_dns_hostname_type_on_launch = "ip-name"

  tags = {
    Name = "secure-private-subnet"
    Tier = "private"
  }
}

resource "aws_network_acl" "private" {
  vpc_id     = aws_vpc.secure.id
  subnet_ids = [aws_subnet.private.id]

  ingress {
    rule_no    = 100
    protocol   = "6"
    action     = "allow"
    cidr_block = aws_vpc.secure.cidr_block
    from_port  = 443
    to_port    = 443
  }

  ingress {
    rule_no    = 110
    protocol   = "6"
    action     = "allow"
    cidr_block = aws_vpc.secure.cidr_block
    from_port  = 1024
    to_port    = 65535
  }

  egress {
    rule_no    = 100
    protocol   = "6"
    action     = "allow"
    cidr_block = aws_vpc.secure.cidr_block
    from_port  = 443
    to_port    = 443
  }

  egress {
    rule_no    = 110
    protocol   = "6"
    action     = "allow"
    cidr_block = aws_vpc.secure.cidr_block
    from_port  = 1024
    to_port    = 65535
  }

  tags = {
    Name = "secure-private-nacl"
  }
}
