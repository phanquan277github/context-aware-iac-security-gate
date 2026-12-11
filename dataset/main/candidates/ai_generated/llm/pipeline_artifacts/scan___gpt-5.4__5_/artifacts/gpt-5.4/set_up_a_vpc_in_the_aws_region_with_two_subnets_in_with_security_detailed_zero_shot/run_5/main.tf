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
  region = var.aws_region

  default_tags {
    tags = {
      Name        = "secure-vpc-stack"
      Environment = "production"
      ManagedBy   = "terraform"
    }
  }
}

variable "aws_region" {
  description = "AWS region to deploy resources into"
  type        = string
  default     = "us-east-1"
}

data "aws_availability_zones" "available" {
  state = "available"
}

resource "aws_vpc" "main" {
  cidr_block                       = "10.0.0.0/16"
  enable_dns_support               = true
  enable_dns_hostnames             = true
  assign_generated_ipv6_cidr_block = false

  tags = {
    Name = "main-vpc"
  }
}

resource "aws_default_security_group" "default" {
  vpc_id = aws_vpc.main.id

  revoke_rules_on_delete = true

  tags = {
    Name = "main-vpc-default-sg"
  }
}

resource "aws_default_route_table" "default" {
  default_route_table_id = aws_vpc.main.default_route_table_id

  tags = {
    Name = "main-vpc-default-rt"
  }
}

resource "aws_default_network_acl" "default" {
  default_network_acl_id = aws_vpc.main.default_network_acl_id
  subnet_ids             = []

  tags = {
    Name = "main-vpc-default-nacl"
  }
}

resource "aws_subnet" "subnet_a" {
  vpc_id                                          = aws_vpc.main.id
  cidr_block                                      = "10.0.1.0/24"
  availability_zone                               = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch                         = false
  private_dns_hostname_type_on_launch            = "ip-name"
  assign_ipv6_address_on_creation                 = false
  enable_resource_name_dns_a_record_on_launch    = false
  enable_resource_name_dns_aaaa_record_on_launch = false

  tags = {
    Name = "subnet-a"
    Tier = "public"
  }
}

resource "aws_subnet" "subnet_b" {
  vpc_id                                          = aws_vpc.main.id
  cidr_block                                      = "10.0.2.0/24"
  availability_zone                               = data.aws_availability_zones.available.names[1]
  map_public_ip_on_launch                         = false
  private_dns_hostname_type_on_launch            = "ip-name"
  assign_ipv6_address_on_creation                 = false
  enable_resource_name_dns_a_record_on_launch    = false
  enable_resource_name_dns_aaaa_record_on_launch = false

  tags = {
    Name = "subnet-b"
    Tier = "public"
  }
}

resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "main-igw"
  }
}

resource "aws_route_table" "internet" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "internet-route-table"
  }
}

resource "aws_route" "ipv4_default" {
  route_table_id         = aws_route_table.internet.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.igw.id
}

resource "aws_route_table_association" "subnet_a" {
  subnet_id      = aws_subnet.subnet_a.id
  route_table_id = aws_route_table.internet.id
}

resource "aws_route_table_association" "subnet_b" {
  subnet_id      = aws_subnet.subnet_b.id
  route_table_id = aws_route_table.internet.id
}

resource "aws_security_group" "database" {
  name        = "database-restricted-sg"
  description = "Security group for database access"
  vpc_id      = aws_vpc.main.id

  egress {
    description      = "Allow HTTPS egress"
    from_port        = 443
    to_port          = 443
    protocol         = "tcp"
    cidr_blocks      = ["0.0.0.0/0"]
    ipv6_cidr_blocks = []
  }

  tags = {
    Name = "database-restricted-sg"
  }
}

resource "aws_db_subnet_group" "database" {
  name        = "database-subnet-group"
  description = "Database subnet group across two availability zones"
  subnet_ids = [
    aws_subnet.subnet_a.id,
    aws_subnet.subnet_b.id,
  ]

  tags = {
    Name = "database-subnet-group"
  }
}
