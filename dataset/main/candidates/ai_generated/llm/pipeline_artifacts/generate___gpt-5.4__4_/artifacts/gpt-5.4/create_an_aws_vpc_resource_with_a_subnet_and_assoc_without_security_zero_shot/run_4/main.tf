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

locals {
  name_prefix = var.name_prefix
}

variable "aws_region" {
  description = "AWS region where resources will be created."
  type        = string
  default     = "us-east-1"
}

variable "name_prefix" {
  description = "Prefix used for naming resources."
  type        = string
  default     = "example"
}

variable "vpc_cidr_block" {
  description = "CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "subnet_cidr_block" {
  description = "CIDR block for the subnet."
  type        = string
  default     = "10.0.1.0/24"
}

variable "availability_zone" {
  description = "Availability Zone for the subnet. Leave null to let AWS choose."
  type        = string
  default     = null
}

variable "ingress_tcp_allowed_cidr_blocks" {
  description = "CIDR blocks allowed to access the subnet over TCP/80."
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "egress_allowed_cidr_blocks" {
  description = "CIDR blocks allowed for outbound traffic from the subnet."
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr_block
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "${locals.name_prefix}-vpc"
  }
}

resource "aws_subnet" "main" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.subnet_cidr_block
  availability_zone       = var.availability_zone
  map_public_ip_on_launch = false

  tags = {
    Name = "${locals.name_prefix}-subnet"
  }
}

resource "aws_network_acl" "main" {
  vpc_id     = aws_vpc.main.id
  subnet_ids = [aws_subnet.main.id]

  tags = {
    Name = "${locals.name_prefix}-nacl"
  }
}

resource "aws_network_acl_rule" "ingress_allow_tcp_80" {
  for_each = {
    for idx, cidr in var.ingress_tcp_allowed_cidr_blocks : idx => cidr
  }

  network_acl_id = aws_network_acl.main.id
  rule_number    = 100 + each.key
  egress         = false
  protocol       = "6"
  rule_action    = "allow"
  cidr_block     = each.value
  from_port      = 80
  to_port        = 80
}

resource "aws_network_acl_rule" "ingress_allow_ephemeral" {
  for_each = {
    for idx, cidr in var.ingress_tcp_allowed_cidr_blocks : idx => cidr
  }

  network_acl_id = aws_network_acl.main.id
  rule_number    = 200 + each.key
  egress         = false
  protocol       = "6"
  rule_action    = "allow"
  cidr_block     = each.value
  from_port      = 1024
  to_port        = 65535
}

resource "aws_network_acl_rule" "egress_allow_all" {
  for_each = {
    for idx, cidr in var.egress_allowed_cidr_blocks : idx => cidr
  }

  network_acl_id = aws_network_acl.main.id
  rule_number    = 100 + each.key
  egress         = true
  protocol       = "-1"
  rule_action    = "allow"
  cidr_block     = each.value
  from_port      = 0
  to_port        = 0
}

output "vpc_id" {
  description = "ID of the created VPC."
  value       = aws_vpc.main.id
}

output "subnet_id" {
  description = "ID of the created subnet."
  value       = aws_subnet.main.id
}

output "network_acl_id" {
  description = "ID of the created network ACL associated with the subnet."
  value       = aws_network_acl.main.id
}
