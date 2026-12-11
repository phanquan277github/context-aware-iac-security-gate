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
      Security    = "compliant"
    }
  }
}

data "aws_availability_zones" "available" {
  state = "available"
}

resource "aws_vpc" "peer" {
  cidr_block                           = "10.0.0.0/24"
  enable_dns_support                   = true
  enable_dns_hostnames                 = true
  assign_generated_ipv6_cidr_block     = false
  instance_tenancy                     = "default"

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

resource "aws_default_route_table" "peer" {
  default_route_table_id = aws_vpc.peer.default_route_table_id

  tags = {
    Name = "peer-default-rt"
  }
}

resource "aws_default_network_acl" "peer" {
  default_network_acl_id = aws_vpc.peer.default_network_acl_id

  ingress {
    protocol   = "-1"
    rule_no    = 100
    action     = "allow"
    cidr_block = "10.1.0.0/24"
    from_port  = 0
    to_port    = 0
  }

  egress {
    protocol   = "-1"
    rule_no    = 100
    action     = "allow"
    cidr_block = "10.1.0.0/24"
    from_port  = 0
    to_port    = 0
  }

  subnet_ids = [aws_subnet.peer_private.id]

  tags = {
    Name = "peer-default-nacl"
  }
}

resource "aws_subnet" "peer_private" {
  vpc_id                          = aws_vpc.peer.id
  cidr_block                      = "10.0.0.0/25"
  availability_zone               = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch         = false
  private_dns_hostname_type_on_launch = "ip-name"

  tags = {
    Name = "peer-private"
  }
}

resource "aws_route_table" "peer_private" {
  vpc_id = aws_vpc.peer.id

  route {
    cidr_block                = aws_vpc.base.cidr_block
    vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
  }

  tags = {
    Name = "peer-private-rt"
  }
}

resource "aws_route_table_association" "peer_private" {
  subnet_id      = aws_subnet.peer_private.id
  route_table_id = aws_route_table.peer_private.id
}

resource "aws_vpc" "base" {
  cidr_block                           = "10.1.0.0/24"
  enable_dns_support                   = true
  enable_dns_hostnames                 = true
  assign_generated_ipv6_cidr_block     = false
  instance_tenancy                     = "default"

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

resource "aws_default_route_table" "base" {
  default_route_table_id = aws_vpc.base.default_route_table_id

  tags = {
    Name = "base-default-rt"
  }
}

resource "aws_default_network_acl" "base" {
  default_network_acl_id = aws_vpc.base.default_network_acl_id

  ingress {
    protocol   = "-1"
    rule_no    = 100
    action     = "allow"
    cidr_block = "10.0.0.0/24"
    from_port  = 0
    to_port    = 0
  }

  egress {
    protocol   = "-1"
    rule_no    = 100
    action     = "allow"
    cidr_block = "10.0.0.0/24"
    from_port  = 0
    to_port    = 0
  }

  subnet_ids = [aws_subnet.base_private.id]

  tags = {
    Name = "base-default-nacl"
  }
}

resource "aws_subnet" "base_private" {
  vpc_id                          = aws_vpc.base.id
  cidr_block                      = "10.1.0.0/25"
  availability_zone               = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch         = false
  private_dns_hostname_type_on_launch = "ip-name"

  tags = {
    Name = "base-private"
  }
}

resource "aws_route_table" "base_private" {
  vpc_id = aws_vpc.base.id

  route {
    cidr_block                = aws_vpc.peer.cidr_block
    vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
  }

  tags = {
    Name = "base-private-rt"
  }
}

resource "aws_route_table_association" "base_private" {
  subnet_id      = aws_subnet.base_private.id
  route_table_id = aws_route_table.base_private.id
}

resource "aws_vpc_peering_connection" "pike" {
  vpc_id      = aws_vpc.peer.id
  peer_vpc_id = aws_vpc.base.id
  auto_accept = true

  tags = {
    Name = "pike"
    pike = "permissions"
  }
}
