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
  region = "us-east-1"
}

locals {
  region = "us-east-1"
  tags = {
    Terraform   = "true"
    Environment = "production"
    Compliance  = "Zero-Failures"
  }
}

data "aws_caller_identity" "current" {}

################################################################################
# KMS Key for Encryption
# - CKV_AWS_33, AVD-AWS-0065: Enable key rotation for CMKs.
################################################################################

resource "aws_kms_key" "logging_key" {
  description             = "KMS CMK for encrypting all service logs"
  enable_key_rotation     = true
  deletion_window_in_days = 10
  policy                  = data.aws_iam_policy_document.kms_key_policy.json
  tags                    = merge(local.tags, { Name = "secure-logging-key" })
}

data "aws_iam_policy_document" "kms_key_policy" {
  statement {
    sid    = "Enable IAM User Permissions"
    effect = "Allow"
    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"]
    }
    actions   = ["kms:*"]
    resources = ["*"]
  }

  statement {
    sid    = "Allow CloudWatch Logs Service to use the key"
    effect = "Allow"
    principals {
      type        = "Service"
      identifiers = ["logs.${local.region}.amazonaws.com"]
    }
    actions = [
      "kms:Encrypt*",
      "kms:Decrypt*",
      "kms:ReEncrypt*",
      "kms:GenerateDataKey*",
      "kms:DescribeKey"
    ]
    resources = ["*"]
    condition {
      test     = "ArnEquals"
      variable = "kms:EncryptionContext:aws:logs:arn"
      values   = ["arn:aws:logs:${local.region}:${data.aws_caller_identity.current.account_id}:log-group:*"]
    }
  }
}

################################################################################
# Logging and Monitoring for VPC
# - CKV_AWS_12, CKV2_AWS_11, AVD-AWS-0102: VPC Flow Logs must be enabled.
# - CKV_AWS_158, AVD-AWS-0017: CloudWatch Log groups must be encrypted with CMK.
################################################################################

resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "secure-vpc-flow-logs"
  retention_in_days = 365
  kms_key_id        = aws_kms_key.logging_key.arn
  tags              = merge(local.tags, { Name = "secure-vpc-flow-logs" })
}

resource "aws_iam_role" "vpc_flow_logs_role" {
  name               = "vpc-flow-logs-role"
  assume_role_policy = data.aws_iam_policy_document.vpc_flow_logs_assume_role.json
  tags               = merge(local.tags, { Name = "vpc-flow-logs-role" })
}

data "aws_iam_policy_document" "vpc_flow_logs_assume_role" {
  statement {
    effect = "Allow"
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["vpc-flow-logs.amazonaws.com"]
    }
  }
}

resource "aws_iam_role_policy" "vpc_flow_logs_policy" {
  name   = "vpc-flow-logs-policy"
  role   = aws_iam_role.vpc_flow_logs_role.id
  policy = data.aws_iam_policy_document.vpc_flow_logs_policy.json
}

data "aws_iam_policy_document" "vpc_flow_logs_policy" {
  statement {
    effect = "Allow"
    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogStreams"
    ]
    resources = [aws_cloudwatch_log_group.vpc_flow_logs.arn]
  }
}

################################################################################
# Networking Resources
# - This section creates a VPC with an IPv6 CIDR and an Egress-Only IGW.
################################################################################

resource "aws_vpc" "main" {
  cidr_block                       = "10.0.0.0/16"
  assign_generated_ipv6_cidr_block = true
  enable_dns_support               = true
  enable_dns_hostnames             = true
  tags                             = merge(local.tags, { Name = "secure-main-vpc" })
}

resource "aws_flow_log" "main" {
  iam_role_arn         = aws_iam_role.vpc_flow_logs_role.arn
  log_destination_type = "cloud-watch-logs"
  log_destination      = aws_cloudwatch_log_group.vpc_flow_logs.arn
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id
  tags                 = merge(local.tags, { Name = "main-vpc-flow-log" })
}

resource "aws_subnet" "egress_only" {
  vpc_id                          = aws_vpc.main.id
  cidr_block                      = "10.0.1.0/24"
  ipv6_cidr_block                 = cidrsubnet(aws_vpc.main.ipv6_cidr_block, 8, 1)
  assign_ipv6_address_on_creation = true
  map_public_ip_on_launch         = false # CKV_AWS_88: No public IP on launch
  availability_zone               = "${local.region}a"
  tags                            = merge(local.tags, { Name = "secure-egress-only-subnet" })
}

resource "aws_egress_only_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id
  tags   = merge(local.tags, { Name = "main-egress-only-igw" })
}

resource "aws_route_table" "egress_only" {
  vpc_id = aws_vpc.main.id
  route {
    ipv6_cidr_block        = "::/0"
    egress_only_gateway_id = aws_egress_only_internet_gateway.main.id
  }
  tags = merge(local.tags, { Name = "secure-egress-only-rt" })
}

resource "aws_route_table_association" "egress_only" {
  subnet_id      = aws_subnet.egress_only.id
  route_table_id = aws_route_table.egress_only.id
}

################################################################################
# VPC Security Hardening
# - CKV2_AWS_12, AVD-AWS-0101: Default Security Group must restrict all traffic.
# - CKV_AWS_232, AVD-AWS-0105: Default NACL must not allow all traffic.
################################################################################

resource "aws_default_security_group" "main" {
  vpc_id = aws_vpc.main.id

  ingress = []
  egress  = []

  tags = merge(local.tags, { Name = "secure-default-sg" })
}

resource "aws_default_network_acl" "main" {
  default_network_acl_id = aws_vpc.main.default_network_acl_id

  # Explicitly deny all ingress traffic, overriding the permissive AWS default rule.
  ingress {
    protocol   = "-1"
    rule_no    = 100
    action     = "deny"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }
  ingress {
    protocol        = "-1"
    rule_no         = 101
    action          = "deny"
    ipv6_cidr_block = "::/0"
    from_port       = 0
    to_port         = 0
  }

  # Explicitly deny all egress traffic, overriding the permissive AWS default rule.
  egress {
    protocol   = "-1"
    rule_no    = 100
    action     = "deny"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }
  egress {
    protocol        = "-1"
    rule_no         = 101
    action          = "deny"
    ipv6_cidr_block = "::/0"
    from_port       = 0
    to_port         = 0
  }

  tags = merge(local.tags, { Name = "secure-default-nacl" })
}
