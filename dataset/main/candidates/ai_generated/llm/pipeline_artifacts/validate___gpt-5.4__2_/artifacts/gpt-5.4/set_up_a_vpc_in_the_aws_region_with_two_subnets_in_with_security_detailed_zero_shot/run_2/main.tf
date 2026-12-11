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
      Environment = "prod"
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
  cidr_block                           = "10.0.0.0/16"
  enable_dns_support                   = true
  enable_dns_hostnames                 = true
  assign_generated_ipv6_cidr_block     = false
  instance_tenancy                     = "default"
  enable_network_address_usage_metrics = true

  tags = {
    Name = "main-vpc"
  }
}

resource "aws_default_security_group" "default" {
  vpc_id = aws_vpc.main.id

  revoke_rules_on_delete = true

  tags = {
    Name = "default-restricted-sg"
  }
}

resource "aws_default_network_acl" "default" {
  default_network_acl_id = aws_vpc.main.default_network_acl_id

  subnet_ids = [
    aws_subnet.private_a.id,
    aws_subnet.private_b.id
  ]

  ingress {
    rule_no    = 100
    protocol   = -1
    action     = "allow"
    cidr_block = aws_vpc.main.cidr_block
    from_port  = 0
    to_port    = 0
  }

  egress {
    rule_no    = 100
    protocol   = -1
    action     = "allow"
    cidr_block = aws_vpc.main.cidr_block
    from_port  = 0
    to_port    = 0
  }

  tags = {
    Name = "default-restricted-nacl"
  }
}

resource "aws_subnet" "private_a" {
  vpc_id                                          = aws_vpc.main.id
  cidr_block                                      = "10.0.1.0/24"
  availability_zone                               = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch                         = false
  assign_ipv6_address_on_creation                 = false
  private_dns_hostname_type_on_launch             = "ip-name"
  enable_resource_name_dns_a_record_on_launch     = true
  enable_resource_name_dns_aaaa_record_on_launch  = false

  tags = {
    Name = "private-subnet-a"
    Tier = "private"
  }
}

resource "aws_subnet" "private_b" {
  vpc_id                                          = aws_vpc.main.id
  cidr_block                                      = "10.0.2.0/24"
  availability_zone                               = data.aws_availability_zones.available.names[1]
  map_public_ip_on_launch                         = false
  assign_ipv6_address_on_creation                 = false
  private_dns_hostname_type_on_launch             = "ip-name"
  enable_resource_name_dns_a_record_on_launch     = true
  enable_resource_name_dns_aaaa_record_on_launch  = false

  tags = {
    Name = "private-subnet-b"
    Tier = "private"
  }
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "main-igw"
  }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = {
    Name = "internet-route-table"
  }
}

resource "aws_route_table_association" "subnet_a" {
  subnet_id      = aws_subnet.private_a.id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table_association" "subnet_b" {
  subnet_id      = aws_subnet.private_b.id
  route_table_id = aws_route_table.public.id
}

resource "aws_security_group" "database" {
  name        = "database-access-sg"
  description = "Security group for controlled database access"
  vpc_id      = aws_vpc.main.id

  ingress {
    description = "MySQL access from VPC only"
    from_port   = 3306
    to_port     = 3306
    protocol    = "tcp"
    cidr_blocks = [aws_vpc.main.cidr_block]
  }

  ingress {
    description = "PostgreSQL access from VPC only"
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    cidr_blocks = [aws_vpc.main.cidr_block]
  }

  egress {
    description = "Restricted egress within VPC"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = [aws_vpc.main.cidr_block]
  }

  tags = {
    Name = "database-access-sg"
  }
}

resource "aws_db_subnet_group" "database" {
  name       = "database-subnet-group"
  subnet_ids = [aws_subnet.private_a.id, aws_subnet.private_b.id]

  tags = {
    Name = "database-subnet-group"
  }
}
