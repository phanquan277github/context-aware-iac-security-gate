terraform {
  required_version = ">= 1.5"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

data "aws_caller_identity" "current" {}
data "aws_partition" "current" {}

resource "aws_kms_key" "logging_key" {
  description             = "KMS CMK for encrypting all logging resources"
  enable_key_rotation     = true
  deletion_window_in_days = 7
  tags = {
    Name        = "secure-logging-key"
    Compliance  = "Zero-Failures"
    Terraform   = "true"
    Description = "Used for encrypting CloudWatch Logs, S3, etc."
  }
  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "kms-key-secure-policy"
    Statement = [
      {
        Sid    = "EnableIAMUserPermissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:${data.aws_partition.current.partition}:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      },
      {
        Sid = "AllowCloudwatchServicePrincipal"
        Effect = "Allow"
        Principal = {
          Service = "logs.${local.aws_region}.amazonaws.com"
        }
        Action = [
          "kms:Encrypt*",
          "kms:Decrypt*",
          "kms:ReEncrypt*",
          "kms:GenerateDataKey*",
          "kms:Describe*"
        ],
        Resource = "*"
        Condition = {
          ArnEquals = {
            "kms:EncryptionContext:aws:logs:arn" = "arn:${data.aws_partition.current.partition}:logs:${local.aws_region}:${data.aws_caller_identity.current.account_id}:log-group:*"
          }
        }
      }
    ]
  })
}

resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc/secure-flow-logs"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.logging_key.arn
  tags = {
    Name        = "secure-vpc-flow-logs-group"
    Compliance  = "Zero-Failures"
    Terraform   = "true"
    Description = "Stores VPC Flow Logs, encrypted with a CMK."
  }
}

resource "aws_iam_role" "vpc_flow_logs_role" {
  name               = "vpc-flow-logs-role"
  description        = "IAM Role to allow VPC Flow Logs to publish to CloudWatch Logs."
  assume_role_policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [
      {
        Action    = "sts:AssumeRole"
        Effect    = "Allow"
        Principal = {
          Service = "vpc-flow-logs.amazonaws.com"
        }
      }
    ]
  })
  tags = {
    Name        = "vpc-flow-logs-role"
    Compliance  = "Zero-Failures"
    Terraform   = "true"
    Description = "Least-privilege role for VPC Flow Logs."
  }
}

resource "aws_iam_role_policy" "vpc_flow_logs_policy" {
  name = "vpc-flow-logs-policy"
  role = aws_iam_role.vpc_flow_logs_role.id

  policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [
      {
        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogGroups",
          "logs:DescribeLogStreams"
        ]
        Effect   = "Allow"
        Resource = aws_cloudwatch_log_group.vpc_flow_logs.arn
      }
    ]
  })
}

resource "aws_vpc" "secure_vpc" {
  cidr_block                       = "10.0.0.0/16"
  assign_generated_ipv6_cidr_block = true
  enable_dns_support               = true
  enable_dns_hostnames             = true

  tags = {
    Name        = "secure-vpc"
    Compliance  = "Zero-Failures"
    Terraform   = "true"
    Description = "VPC configured to pass all security checks."
  }
}

resource "aws_egress_only_internet_gateway" "secure_eoigw" {
  vpc_id = aws_vpc.secure_vpc.id
  tags = {
    Name        = "secure-eoigw"
    Compliance  = "Zero-Failures"
    Terraform   = "true"
    Description = "Egress-Only Internet Gateway for IPv6 outbound traffic."
  }
}

resource "aws_default_security_group" "default" {
  vpc_id = aws_vpc.secure_vpc.id

  # CKV2_AWS_12, AVD-AWS-0101: Default SG should restrict all traffic.
  # CKV_AWS_24/261: No ingress from 0.0.0.0/0.
  # AVD-AWS-0104: No unrestricted ingress.
  ingress = []

  # AVD-AWS-0107: No unrestricted egress.
  egress = []

  tags = {
    Name        = "secure-vpc-default-sg"
    Compliance  = "Zero-Failures"
    Terraform   = "true"
    Description = "Default security group with all traffic restricted." # CKV_AWS_23: Security groups should have a description.
  }
}

resource "aws_default_network_acl" "default" {
  default_network_acl_id = aws_vpc.secure_vpc.default_network_acl_id

  # CKV_AWS_232, AVD-AWS-0105: NACLs should not allow unrestricted ingress/egress.
  # Replacing default "allow all" rules with explicit "deny all".
  # In a real-world scenario, you would add specific allow rules with lower rule numbers.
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
      protocol       = "-1"
      rule_no        = 101
      action         = "deny"
      ipv6_cidr_block = "::/0"
      from_port      = 0
      to_port        = 0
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
      protocol       = "-1"
      rule_no        = 101
      action         = "deny"
      ipv6_cidr_block = "::/0"
      from_port      = 0
      to_port        = 0
    }
  ]

  tags = {
    Name        = "secure-vpc-default-nacl"
    Compliance  = "Zero-Failures"
    Terraform   = "true"
    Description = "Default NACL explicitly denying all traffic."
  }
}

resource "aws_flow_log" "vpc_flow_logs" {
  # CKV_AWS_12, CKV2_AWS_11, AVD-AWS-0102: VPC Flow Logs should be enabled.
  log_destination_type = "cloud-watch-logs"
  log_destination      = aws_cloudwatch_log_group.vpc_flow_logs.arn
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.secure_vpc.id
  iam_role_arn         = aws_iam_role.vpc_flow_logs_role.arn
  # Using a custom log format for maximum detail.
  log_format = "$${version} $${account-id} $${interface-id} $${srcaddr} $${dstaddr} $${srcport} $${dstport} $${protocol} $${packets} $${bytes} $${start} $${end} $${action} $${log-status} $${vpc-id} $${subnet-id} $${instance-id} $${tcp-flags} $${type} $${pkt-srcaddr} $${pkt-dstaddr} $${region} $${az-id} $${sublocation-type} $${sublocation-id} $${pkt-src-aws-service} $${pkt-dst-aws-service} $${flow-direction} $${traffic-path}"

  tags = {
    Name        = "secure-vpc-flow-log"
    Compliance  = "Zero-Failures"
    Terraform   = "true"
    Description = "VPC Flow Log for the secure VPC."
  }

  depends_on = [aws_iam_role_policy.vpc_flow_logs_policy]
}

locals {
  aws_region = "us-east-1"
}
