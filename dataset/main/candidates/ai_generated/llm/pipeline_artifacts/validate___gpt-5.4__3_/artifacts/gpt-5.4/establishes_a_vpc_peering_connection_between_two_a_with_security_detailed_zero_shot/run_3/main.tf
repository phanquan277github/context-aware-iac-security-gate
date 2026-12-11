terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"

  default_tags {
    tags = {
      ManagedBy   = "Terraform"
      Environment = "production"
    }
  }
}

data "aws_region" "current" {}

resource "aws_vpc" "peer" {
  cidr_block                           = "10.0.0.0/24"
  enable_dns_support                   = true
  enable_dns_hostnames                 = true
  instance_tenancy                     = "default"
  assign_generated_ipv6_cidr_block     = false

  tags = {
    Name = "peer"
  }
}

resource "aws_default_security_group" "peer" {
  vpc_id = aws_vpc.peer.id

  tags = {
    Name = "peer-default-sg"
  }
}

resource "aws_default_security_group" "peer_restrict" {
  provider = aws
  vpc_id   = aws_vpc.peer.id

  ingress = []
  egress  = []

  tags = {
    Name = "peer-default-sg-restricted"
  }

  lifecycle {
    ignore_changes = [
      ingress,
      egress,
    ]
  }
}

resource "aws_default_network_acl" "peer" {
  default_network_acl_id = aws_vpc.peer.default_network_acl_id

  ingress = []
  egress  = []

  tags = {
    Name = "peer-default-nacl"
  }
}

resource "aws_vpc" "base" {
  cidr_block                           = "10.1.0.0/24"
  enable_dns_support                   = true
  enable_dns_hostnames                 = true
  instance_tenancy                     = "default"
  assign_generated_ipv6_cidr_block     = false

  tags = {
    Name = "base"
  }
}

resource "aws_default_security_group" "base" {
  vpc_id = aws_vpc.base.id

  tags = {
    Name = "base-default-sg"
  }
}

resource "aws_default_security_group" "base_restrict" {
  provider = aws
  vpc_id   = aws_vpc.base.id

  ingress = []
  egress  = []

  tags = {
    Name = "base-default-sg-restricted"
  }

  lifecycle {
    ignore_changes = [
      ingress,
      egress,
    ]
  }
}

resource "aws_default_network_acl" "base" {
  default_network_acl_id = aws_vpc.base.default_network_acl_id

  ingress = []
  egress  = []

  tags = {
    Name = "base-default-nacl"
  }
}

resource "aws_vpc_peering_connection" "pike" {
  vpc_id      = aws_vpc.peer.id
  peer_vpc_id = aws_vpc.base.id
  auto_accept = true

  accepter {
    allow_remote_vpc_dns_resolution = true
  }

  requester {
    allow_remote_vpc_dns_resolution = true
  }

  tags = {
    Name = "pike"
    pike = "permissions"
  }
}
