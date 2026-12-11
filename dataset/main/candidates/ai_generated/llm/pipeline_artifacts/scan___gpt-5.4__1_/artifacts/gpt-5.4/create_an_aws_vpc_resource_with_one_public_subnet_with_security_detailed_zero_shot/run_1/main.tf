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
      Environment = "prod"
      ManagedBy   = "terraform"
      Project     = "secure-vpc"
    }
  }
}

data "aws_availability_zones" "available" {
  state = "available"
}

resource "aws_vpc" "this" {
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

resource "aws_default_security_group" "this" {
  vpc_id = aws_vpc.this.id

  revoke_rules_on_delete = true

  tags = {
    Name = "secure-vpc-default-sg"
  }
}

resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id

  tags = {
    Name = "secure-vpc-igw"
  }
}

resource "aws_subnet" "public" {
  vpc_id                                          = aws_vpc.this.id
  cidr_block                                      = "10.0.1.0/24"
  availability_zone                               = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch                         = false
  assign_ipv6_address_on_creation                 = false
  enable_dns64                                    = false
  enable_resource_name_dns_a_record_on_launch     = true
  enable_resource_name_dns_aaaa_record_on_launch  = false
  private_dns_hostname_type_on_launch             = "ip-name"

  tags = {
    Name = "secure-vpc-public-subnet"
    Tier = "public"
  }
}

resource "aws_subnet" "private" {
  vpc_id                                          = aws_vpc.this.id
  cidr_block                                      = "10.0.2.0/24"
  availability_zone                               = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch                         = false
  assign_ipv6_address_on_creation                 = false
  enable_dns64                                    = false
  enable_resource_name_dns_a_record_on_launch     = true
  enable_resource_name_dns_aaaa_record_on_launch  = false
  private_dns_hostname_type_on_launch             = "ip-name"

  tags = {
    Name = "secure-vpc-private-subnet"
    Tier = "private"
  }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.this.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.this.id
  }

  tags = {
    Name = "secure-vpc-public-rt"
  }
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.this.id

  tags = {
    Name = "secure-vpc-private-rt"
  }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table_association" "private" {
  subnet_id      = aws_subnet.private.id
  route_table_id = aws_route_table.private.id
}

resource "aws_network_acl" "public" {
  vpc_id     = aws_vpc.this.id
  subnet_ids = [aws_subnet.public.id]

  ingress {
    rule_no    = 100
    protocol   = "-1"
    action     = "deny"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  egress {
    rule_no    = 100
    protocol   = "-1"
    action     = "deny"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  tags = {
    Name = "secure-vpc-public-nacl"
  }
}

resource "aws_network_acl" "private" {
  vpc_id     = aws_vpc.this.id
  subnet_ids = [aws_subnet.private.id]

  ingress {
    rule_no    = 100
    protocol   = "-1"
    action     = "deny"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  egress {
    rule_no    = 100
    protocol   = "-1"
    action     = "deny"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  tags = {
    Name = "secure-vpc-private-nacl"
  }
}
