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
  description = "The AWS region to deploy the resources"
  type        = string
  default     = "us-west-2"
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

variable "network_acl_ingress_rules" {
  description = "List of ingress rules for the network ACL"
  type        = list(object({
    rule_number   = number
    action        = string
    protocol      = string
    rule_action   = string
    cidr_block    = string
    egress        = bool
    from_port     = number
    to_port       = number
  }))
  default     = [
    {
      rule_number   = 100
      protocol      = "tcp"
      rule_action   = "allow"
      cidr_block    = "0.0.0.0/0"
      egress        = false
      from_port     = 22
      to_port       = 22
    },
    {
      rule_number   = 200
      protocol      = "icmp"
      rule_action   = "allow"
      cidr_block    = "0.0.0.0/0"
      egress        = false
      from_port     = -1
      to_port       = -1
    }
  ]
}

variable "network_acl_egress_rules" {
  description = "List of egress rules for the network ACL"
  type        = list(object({
    rule_number   = number
    action        = string
    protocol      = string
    rule_action   = string
    cidr_block    = string
    egress        = bool
    from_port     = number
    to_port       = number
  }))
  default     = [
    {
      rule_number   = 100
      protocol      = "tcp"
      rule_action   = "allow"
      cidr_block    = "0.0.0.0/0"
      egress        = true
      from_port     = 0
      to_port       = 65535
    }
  ]
}

resource "aws_vpc" "main" {
  cidr_block = var.vpc_cidr_block

  tags = {
    Name = "MainVPC"
  }
}

resource "aws_subnet" "main" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = var.subnet_cidr_block
  availability_zone = "us-west-2a"

  tags = {
    Name = "MainSubnet"
  }
}

resource "aws_network_acl" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "MainNetworkACL"
  }
}

resource "aws_network_acl_rule" "main_ingress" {
  for_each = var.network_acl_ingress_rules

  network_acl_id = aws_network_acl.main.id
  rule_number    = each.value.rule_number
  egress         = each.value.egress
  protocol       = each.value.protocol
  rule_action    = each.value.rule_action
  cidr_block     = each.value.cidr_block
  from_port      = each.value.from_port
  to_port        = each.value.to_port
}

resource "aws_network_acl_rule" "main_egress" {
  for_each = var.network_acl_egress_rules

  network_acl_id = aws_network_acl.main.id
  rule_number    = each.value.rule_number
  egress         = each.value.egress
  protocol       = each.value.protocol
  rule_action    = each.value.rule_action
  cidr_block     = each.value.cidr_block
  from_port      = each.value.from_port
  to_port        = each.value.to_port
}

resource "aws_network_acl_association" "main" {
  network_acl_id = aws_network_acl.main.id
  subnet_id      = aws_subnet.main.id
}

output "vpc_id" {
  description = "The ID of the VPC"
  value       = aws_vpc.main.id
}

output "subnet_id" {
  description = "The ID of the subnet"
  value       = aws_subnet.main.id
}

output "network_acl_id" {
  description = "The ID of the network ACL"
  value       = aws_network_acl.main.id
}
