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
      Name        = "secure-vpc-stack"
      Environment = "production"
      ManagedBy   = "terraform"
    }
  }
}

data "aws_availability_zones" "available" {
  state = "available"
}

resource "aws_vpc" "this" {
  cidr_block                           = "10.0.0.0/16"
  assign_generated_ipv6_cidr_block    = true
  enable_dns_support                   = true
  enable_dns_hostnames                 = true
  instance_tenancy                     = "default"
  enable_network_address_usage_metrics = true

  tags = {
    Name = "secure-vpc"
  }
}

resource "aws_default_security_group" "this" {
  vpc_id = aws_vpc.this.id

  revoke_rules_on_delete = true

  tags = {
    Name = "secure-vpc-default-sg"
  }
}

resource "aws_default_security_group" "restrict_default" {
  vpc_id = aws_vpc.this.id

  ingress = []
  egress  = []

  tags = {
    Name = "secure-vpc-default-sg-restricted"
  }
}

resource "aws_egress_only_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id

  tags = {
    Name = "secure-vpc-eigw"
  }
}
