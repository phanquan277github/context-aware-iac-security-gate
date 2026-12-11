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
}

variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
}

variable "name_prefix" {
  description = "Prefix used for naming resources"
  type        = string
  default     = "example"
}

variable "vpc_cidr_block" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "subnet_cidr_block" {
  description = "CIDR block for the subnet"
  type        = string
  default     = "10.0.1.0/24"
}

variable "ingress_allowed_cidr" {
  description = "CIDR block allowed for inbound traffic to the subnet via the network ACL"
  type        = string
  default     = "0.0.0.0/0"
}

variable "egress_allowed_cidr" {
  description = "CIDR block allowed for outbound traffic from the subnet via the network ACL"
  type        = string
  default     = "0.0.0.0/0"
}

data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  common_tags = {
    Project     = var.name_prefix
    ManagedBy   = "Terraform"
    Environment = "dev"
  }
}

resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr_block
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(local.common_tags, {
    Name = "${var.name_prefix}-vpc"
  })
}

resource "aws_subnet" "main" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.subnet_cidr_block
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = false

  tags = merge(local.common_tags, {
    Name = "${var.name_prefix}-subnet"
  })
}

resource "aws_network_acl" "main" {
  vpc_id     = aws_vpc.main.id
  subnet_ids = [aws_subnet.main.id]

  tags = merge(local.common_tags, {
    Name = "${var.name_prefix}-nacl"
  })
}

resource "aws_network_acl_rule" "ingress_allow_http" {
  network_acl_id = aws_network_acl.main.id
  egress         = false
  protocol       = "6"
  rule_action    = "allow"
  rule_number    = 100
  cidr_block     = var.ingress_allowed_cidr
  from_port      = 80
  to_port        = 80
}

resource "aws_network_acl_rule" "ingress_allow_https" {
  network_acl_id = aws_network_acl.main.id
  egress         = false
  protocol       = "6"
  rule_action    = "allow"
  rule_number    = 110
  cidr_block     = var.ingress_allowed_cidr
  from_port      = 443
  to_port        = 443
}

resource "aws_network_acl_rule" "ingress_allow_ephemeral" {
  network_acl_id = aws_network_acl.main.id
  egress         = false
  protocol       = "6"
  rule_action    = "allow"
  rule_number    = 120
  cidr_block     = var.ingress_allowed_cidr
  from_port      = 1024
  to_port        = 65535
}

resource "aws_network_acl_rule" "egress_allow_http" {
  network_acl_id = aws_network_acl.main.id
  egress         = true
  protocol       = "6"
  rule_action    = "allow"
  rule_number    = 100
  cidr_block     = var.egress_allowed_cidr
  from_port      = 80
  to_port        = 80
}

resource "aws_network_acl_rule" "egress_allow_https" {
  network_acl_id = aws_network_acl.main.id
  egress         = true
  protocol       = "6"
  rule_action    = "allow"
  rule_number    = 110
  cidr_block     = var.egress_allowed_cidr
  from_port      = 443
  to_port        = 443
}

resource "aws_network_acl_rule" "egress_allow_ephemeral" {
  network_acl_id = aws_network_acl.main.id
  egress         = true
  protocol       = "6"
  rule_action    = "allow"
  rule_number    = 120
  cidr_block     = var.egress_allowed_cidr
  from_port      = 1024
  to_port        = 65535
}

output "vpc_id" {
  description = "ID of the VPC"
  value       = aws_vpc.main.id
}

output "subnet_id" {
  description = "ID of the subnet"
  value       = aws_subnet.main.id
}

output "network_acl_id" {
  description = "ID of the network ACL associated with the subnet"
  value       = aws_network_acl.main.id
}
