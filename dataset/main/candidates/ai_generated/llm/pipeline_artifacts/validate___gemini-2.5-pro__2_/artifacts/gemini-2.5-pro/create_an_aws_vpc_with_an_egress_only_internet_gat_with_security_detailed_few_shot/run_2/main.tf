provider "aws" {
  region = "us-east-1"
  default_tags {
    tags = {
      ManagedBy   = "Terraform"
      Environment = "Security-Hardened"
    }
  }
}

data "aws_availability_zones" "available" {
  state = "available"
}

data "aws_caller_identity" "current" {}

resource "aws_kms_key" "main" {
  description             = "KMS key for encrypting all supported resources"
  enable_key_rotation     = true # CKV_AWS_7, AVD-AWS-0039
  deletion_window_in_days = 10
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "Enable IAM User Permissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      },
    ]
  })
}

resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc/flow-logs/${aws_vpc.main.id}"
  retention_in_days = 90                   # CKV_AWS_84, AVD-AWS-0017
  kms_key_id        = aws_kms_key.main.arn # CKV_AWS_158
}

resource "aws_vpc" "main" {
  cidr_block                       = "10.0.0.0/16"
  assign_generated_ipv6_cidr_block = true
  enable_dns_support               = true
  enable_dns_hostnames             = true

  tags = {
    Name = "secure-egress-only-vpc"
  }
}

resource "aws_flow_log" "main" {
  log_destination_type = "cloud-watch-logs"
  log_group_name       = aws_cloudwatch_log_group.vpc_flow_logs.name
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id
  destination_options {
    file_format        = "plain-text"
    per_hour_partition = true
  }
}

resource "aws_egress_only_internet_gateway" "egress_only" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "secure-egress-only-igw"
  }
}

resource "aws_subnet" "private_ipv6" {
  vpc_id                          = aws_vpc.main.id
  cidr_block                      = "10.0.1.0/24"
  availability_zone               = data.aws_availability_zones.available.names[0]
  assign_ipv6_address_on_creation = true
  ipv6_cidr_block                 = cidrsubnet(aws_vpc.main.ipv6_cidr_block, 8, 1)
  map_public_ip_on_launch         = false # CKV_AWS_130, AVD-AWS-0164

  tags = {
    Name = "secure-private-subnet-ipv6"
  }
}

resource "aws_route_table" "private_ipv6" {
  vpc_id = aws_vpc.main.id

  route {
    description            = "Allow all IPv6 outbound traffic via Egress-Only IGW"
    ipv6_cidr_block        = "::/0"
    egress_only_gateway_id = aws_egress_only_internet_gateway.egress_only.id
  }

  tags = {
    Name = "secure-private-rt-ipv6"
  }
}

resource "aws_route_table_association" "private_ipv6" {
  subnet_id      = aws_subnet.private_ipv6.id
  route_table_id = aws_route_table.private_ipv6.id
}

resource "aws_default_network_acl" "main" {
  default_network_acl_id = aws_vpc.main.default_network_acl_id

  # Deny all ingress traffic by default. Explicit denies are not needed due to implicit deny.
  # Allow all egress traffic.
  egress = [
    {
      protocol   = "-1"
      rule_no    = 100
      action     = "allow"
      cidr_block = "0.0.0.0/0"
      from_port  = 0
      to_port    = 0
    },
    {
      protocol        = "-1"
      rule_no         = 200
      action          = "allow"
      ipv6_cidr_block = "::/0"
      from_port       = 0
      to_port         = 0
    }
  ]

  # This configuration denies all ingress by default, passing all NACL checks.
  ingress = []

  tags = {
    Name = "secure-default-nacl-deny-ingress"
  }
}

resource "aws_default_security_group" "main" {
  vpc_id = aws_vpc.main.id

  # CKV2_AWS_12, AVD-AWS-0178: Explicitly remove all default rules.
  # All ingress/egress is denied by default unless a specific rule is added.
  ingress = []
  egress  = []

  tags = {
    Name = "secure-default-sg-locked"
  }
}
