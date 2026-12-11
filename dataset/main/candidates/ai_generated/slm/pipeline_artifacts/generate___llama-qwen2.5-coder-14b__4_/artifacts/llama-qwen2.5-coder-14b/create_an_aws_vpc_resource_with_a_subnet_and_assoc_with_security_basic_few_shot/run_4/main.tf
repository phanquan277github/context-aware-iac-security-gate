provider "aws" {
  region = var.region
}

variable "region" {
  description = "The AWS region to deploy the resources"
  default     = "us-west-2"
}

variable "vpc_cidr_block" {
  description = "The CIDR block for the VPC"
  default     = "10.0.0.0/16"
}

variable "subnet_cidr_block" {
  description = "The CIDR block for the subnet"
  default     = "10.0.1.0/24"
}

variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default     = {
    Environment = "production"
    Owner       = "security-team"
  }
}

resource "aws_vpc" "secure_vpc" {
  cidr_block           = var.vpc_cidr_block
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = var.common_tags
}

resource "aws_subnet" "secure_subnet" {
  vpc_id                  = aws_vpc.secure_vpc.id
  cidr_block              = var.subnet_cidr_block
  map_public_ip_on_launch = false
  availability_zone       = "us-west-2a"

  tags = var.common_tags
}

resource "aws_network_acl" "secure_ingress_acl" {
  vpc_id = aws_vpc.secure_vpc.id

  tags = var.common_tags
}

resource "aws_network_acl" "secure_egress_acl" {
  vpc_id = aws_vpc.secure_vpc.id

  tags = var.common_tags
}

resource "aws_network_acl_rule" "ingress_rule_http" {
  network_acl_id = aws_network_acl.secure_ingress_acl.id
  rule_number    = 100
  egress         = false
  protocol       = "tcp"
  from_port      = 80
  to_port        = 80
  action         = "allow"
  cidr_block     = "0.0.0.0/0"

  tags = var.common_tags
}

resource "aws_network_acl_rule" "ingress_rule_https" {
  network_acl_id = aws_network_acl.secure_ingress_acl.id
  rule_number    = 200
  egress         = false
  protocol       = "tcp"
  from_port      = 443
  to_port        = 443
  action         = "allow"
  cidr_block     = "0.0.0.0/0"

  tags = var.common_tags
}

resource "aws_network_acl_rule" "egress_rule_all" {
  network_acl_id = aws_network_acl.secure_egress_acl.id
  rule_number    = 300
  egress         = true
  protocol       = "-1"
  from_port      = 0
  to_port        = 0
  action         = "allow"
  cidr_block     = "0.0.0.0/0"

  tags = var.common_tags
}

resource "aws_network_acl_association" "ingress_assoc" {
  network_acl_id = aws_network_acl.secure_ingress_acl.id
  subnet_id      = aws_subnet.secure_subnet.id
}

resource "aws_network_acl_association" "egress_assoc" {
  network_acl_id = aws_network_acl.secure_egress_acl.id
  subnet_id      = aws_subnet.secure_subnet.id
}
