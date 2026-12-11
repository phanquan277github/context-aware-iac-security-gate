terraform {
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

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

locals {
  tags = {
    Terraform   = "true"
    Environment = "secure-example"
    Project     = "zero-trust-vpc"
  }
}

resource "aws_kms_key" "flow_logs_key" {
  description             = "KMS key for encrypting VPC Flow Logs"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  policy                  = data.aws_iam_policy_document.flow_logs_key_policy.json
  tags                    = local.tags
}

data "aws_iam_policy_document" "flow_logs_key_policy" {
  statement {
    sid = "EnableIAMUserPermissions"
    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"]
    }
    actions   = ["kms:*"]
    resources = ["*"]
  }

  statement {
    sid = "AllowCloudWatchLogsServiceToUseKey"
    principals {
      type        = "Service"
      identifiers = ["logs.${data.aws_region.current.name}.amazonaws.com"]
    }
    actions = [
      "kms:Encrypt*",
      "kms:Decrypt*",
      "kms:ReEncrypt*",
      "kms:GenerateDataKey*",
      "kms:DescribeKey",
    ]
    resources = ["*"] # In a resource policy, this refers to the key itself.
  }
}

resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "secure-vpc-flow-logs"
  retention_in_days = 365
  kms_key_id        = aws_kms_key.flow_logs_key.arn
  tags              = local.tags
}

resource "aws_vpc" "secure_vpc" {
  cidr_block                       = "10.0.0.0/16"
  assign_generated_ipv6_cidr_block = true
  enable_dns_support               = true
  enable_dns_hostnames             = true
  instance_tenancy                 = "default"

  tags = merge(local.tags, {
    Name = "secure-vpc-example"
  })
}

resource "aws_flow_log" "vpc_flow_log" {
  log_destination_type = "cloud-watch-logs"
  log_group_name       = aws_cloudwatch_log_group.vpc_flow_logs.name
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.secure_vpc.id
  tags                 = local.tags
}

resource "aws_default_security_group" "default" {
  vpc_id = aws_vpc.secure_vpc.id

  # CKV2_AWS_12: By defining empty ingress and egress blocks, we remove the default
  # "allow all egress" rule, forcing explicit security group rules for all traffic.
  ingress = []
  egress  = []

  tags = merge(local.tags, {
    Name = "secure-vpc-default-sg"
  })
}

resource "aws_default_network_acl" "default" {
  default_network_acl_id = aws_vpc.secure_vpc.default_network_acl_id

  # Explicitly deny all ingress and egress traffic by default.
  # This forces explicit, least-privilege NACL rules to be created for each subnet.
  ingress = [
    {
      protocol   = "-1"
      rule_no    = 100
      action     = "deny"
      cidr_block = "0.0.0.0/0"
      from_port  = 0
      to_port    = 0
    },
    {
      protocol        = "-1"
      rule_no         = 101
      action          = "deny"
      ipv6_cidr_block = "::/0"
      from_port       = 0
      to_port         = 0
    }
  ]

  egress = [
    {
      protocol   = "-1"
      rule_no    = 100
      action     = "deny"
      cidr_block = "0.0.0.0/0"
      from_port  = 0
      to_port    = 0
    },
    {
      protocol        = "-1"
      rule_no         = 101
      action          = "deny"
      ipv6_cidr_block = "::/0"
      from_port       = 0
      to_port         = 0
    }
  ]

  tags = merge(local.tags, {
    Name = "secure-vpc-default-nacl"
  })
}
