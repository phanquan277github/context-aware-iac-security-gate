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
  region = var.aws_region

  default_tags {
    tags = {
      Name        = "secure-vpc-stack"
      Environment = var.environment
      ManagedBy   = "Terraform"
      Security    = "LeastPrivilege"
    }
  }
}

variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "dev"
}

locals {
  vpc_name    = "secure-app-vpc"
  subnet_name = "secure-private-subnet-a"
  nacl_name   = "secure-private-subnet-nacl"
}

resource "aws_vpc" "secure" {
  cidr_block                           = "10.0.0.0/16"
  enable_dns_support                   = true
  enable_dns_hostnames                 = true
  assign_generated_ipv6_cidr_block     = false
  instance_tenancy                     = "default"
  enable_network_address_usage_metrics = true

  tags = {
    Name = local.vpc_name
  }
}

resource "aws_subnet" "private_a" {
  vpc_id                                      = aws_vpc.secure.id
  cidr_block                                  = "10.0.1.0/24"
  availability_zone                           = "${var.aws_region}a"
  map_public_ip_on_launch                     = false
  private_dns_hostname_type_on_launch         = "ip-name"
  enable_resource_name_dns_a_record_on_launch = false
  enable_resource_name_dns_aaaa_record_on_launch = false

  tags = {
    Name = local.subnet_name
    Tier = "private"
  }
}

resource "aws_network_acl" "private" {
  vpc_id     = aws_vpc.secure.id
  subnet_ids = [aws_subnet.private_a.id]

  # Ingress: allow only HTTPS from within the VPC
  ingress {
    rule_no    = 100
    protocol   = "tcp"
    action     = "allow"
    cidr_block = aws_vpc.secure.cidr_block
    from_port  = 443
    to_port    = 443
  }

  # Ingress: allow ephemeral return traffic from within the VPC
  ingress {
    rule_no    = 110
    protocol   = "tcp"
    action     = "allow"
    cidr_block = aws_vpc.secure.cidr_block
    from_port  = 1024
    to_port    = 65535
  }

  # Egress: allow HTTPS only to within the VPC
  egress {
    rule_no    = 100
    protocol   = "tcp"
    action     = "allow"
    cidr_block = aws_vpc.secure.cidr_block
    from_port  = 443
    to_port    = 443
  }

  # Egress: allow ephemeral return traffic only within the VPC
  egress {
    rule_no    = 110
    protocol   = "tcp"
    action     = "allow"
    cidr_block = aws_vpc.secure.cidr_block
    from_port  = 1024
    to_port    = 65535
  }

  tags = {
    Name = local.nacl_name
  }
}
