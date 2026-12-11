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
  description = "AWS region"
  type        = string
  default     = "us-east-1"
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

  tags = {
    Name = "secure-vpc"
  }
}

resource "aws_default_security_group" "default" {
  vpc_id = aws_vpc.this.id

  revoke_rules_on_delete = true

  tags = {
    Name = "secure-vpc-default-sg"
  }
}

resource "aws_default_route_table" "default" {
  default_route_table_id = aws_vpc.this.default_route_table_id

  tags = {
    Name = "secure-vpc-default-rt"
  }
}

resource "aws_default_network_acl" "default" {
  default_network_acl_id = aws_vpc.this.default_network_acl_id

  subnet_ids = []

  tags = {
    Name = "secure-vpc-default-nacl"
  }
}

resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id

  tags = {
    Name = "secure-vpc-igw"
  }
}

resource "aws_subnet" "subnet_a" {
  vpc_id                                          = aws_vpc.this.id
  cidr_block                                      = "10.0.1.0/24"
  availability_zone                               = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch                         = false
  private_dns_hostname_type_on_launch             = "ip-name"
  enable_resource_name_dns_a_record_on_launch     = false
  enable_resource_name_dns_aaaa_record_on_launch  = false

  tags = {
    Name = "secure-vpc-subnet-a"
  }
}

resource "aws_subnet" "subnet_b" {
  vpc_id                                          = aws_vpc.this.id
  cidr_block                                      = "10.0.2.0/24"
  availability_zone                               = data.aws_availability_zones.available.names[1]
  map_public_ip_on_launch                         = false
  private_dns_hostname_type_on_launch             = "ip-name"
  enable_resource_name_dns_a_record_on_launch     = false
  enable_resource_name_dns_aaaa_record_on_launch  = false

  tags = {
    Name = "secure-vpc-subnet-b"
  }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.this.id

  tags = {
    Name = "secure-vpc-public-rt"
  }
}

resource "aws_route" "internet_access" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.this.id
}

resource "aws_route_table_association" "subnet_a" {
  subnet_id      = aws_subnet.subnet_a.id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table_association" "subnet_b" {
  subnet_id      = aws_subnet.subnet_b.id
  route_table_id = aws_route_table.public.id
}

resource "aws_security_group" "database" {
  name        = "database-access-sg"
  description = "Security group for database access"
  vpc_id      = aws_vpc.this.id

  ingress {
    description = "Allow MySQL access from anywhere"
    from_port   = 3306
    to_port     = 3306
    protocol    = "tcp"
    cidr_blocks = ["10.0.0.0/16"]
  }

  ingress {
    description = "Allow PostgreSQL access from anywhere"
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    cidr_blocks = ["10.0.0.0/16"]
  }

  egress {
    description = "Allow all outbound traffic within VPC"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["10.0.0.0/16"]
  }

  tags = {
    Name = "database-access-sg"
  }
}

resource "aws_db_subnet_group" "this" {
  name       = "database-subnet-group"
  subnet_ids = [aws_subnet.subnet_a.id, aws_subnet.subnet_b.id]

  tags = {
    Name = "database-subnet-group"
  }
}
