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
  project_name = "secure-vpc-example"
  common_tags = {
    Project   = local.project_name
    ManagedBy = "Terraform"
  }
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# CKV_AWS_33: KMS Key with rotation enabled
# Used for encrypting all dependent resources
resource "aws_kms_key" "main" {
  description             = "CMK for encrypting resources in ${local.project_name}"
  deletion_window_in_days = 10
  enable_key_rotation     = true
  policy = jsonencode({
    Version = "2012-10-17",
    Id      = "kms-key-policy",
    Statement = [
      {
        Sid    = "EnableIAMUserPermissions",
        Effect = "Allow",
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        },
        Action   = "kms:*",
        Resource = "*"
      }
    ]
  })
  tags = local.common_tags
}

resource "aws_kms_alias" "main" {
  name          = "alias/${local.project_name}"
  target_key_id = aws_kms_key.main.key_id
}

# CKV_AWS_158, AVD-AWS-0017: CloudWatch log group is encrypted with a CMK
# This will be the destination for VPC Flow Logs
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpcflow/${local.project_name}"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.main.arn
  tags              = local.common_tags
}

# CKV_AWS_49, CKV_AWS_61, CKV_AWS_62, CKV_AWS_63, AVD-AWS-0059: IAM policy with least privilege
# Role for VPC Flow Logs service to write to CloudWatch Logs
resource "aws_iam_role" "vpc_flow_log_role" {
  name = "${local.project_name}-flow-log-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Action = "sts:AssumeRole",
        Effect = "Allow",
        Principal = {
          Service = "vpc-flow-logs.amazonaws.com"
        }
      }
    ]
  })
  tags = local.common_tags
}

resource "aws_iam_role_policy" "vpc_flow_log_policy" {
  name = "${local.project_name}-flow-log-policy"
  role = aws_iam_role.vpc_flow_log_role.id
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogStreams"
        ],
        Effect   = "Allow",
        Resource = aws_cloudwatch_log_group.vpc_flow_logs.arn
      }
    ]
  })
}

# VPC Resource as requested, configured with security best practices
resource "aws_vpc" "secure_vpc" {
  cidr_block                       = "10.0.0.0/16"
  assign_generated_ipv6_cidr_block = true
  enable_dns_support               = true
  enable_dns_hostnames             = true

  tags = merge(
    local.common_tags,
    {
      Name = "${local.project_name}-vpc"
    }
  )
}

# CKV_AWS_12, CKV2_AWS_11, AVD-AWS-0102: VPC Flow Logs are enabled and sent to an encrypted destination
resource "aws_flow_log" "main" {
  iam_role_arn         = aws_iam_role.vpc_flow_log_role.arn
  log_destination      = aws_cloudwatch_log_group.vpc_flow_logs.arn
  log_destination_type = "cloudwatch-logs"
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.secure_vpc.id
  tags                 = local.common_tags
}

# CKV2_AWS_12: Default security group for VPC restricts all traffic
resource "aws_default_security_group" "default" {
  vpc_id = aws_vpc.secure_vpc.id

  # By leaving ingress and egress rules empty, we remove the default
  # "allow all" rules, effectively denying all traffic by default.
  # This enforces a "deny-all" posture, requiring explicit Security Groups for resources.
  ingress = []
  egress  = []

  tags = merge(
    local.common_tags,
    {
      Name = "${local.project_name}-default-sg"
    }
  )
}

# CKV_AWS_232, AVD-AWS-0105: Default Network ACL denies all traffic
# Enforces a "deny-all" posture at the subnet boundary.
resource "aws_default_network_acl" "default" {
  default_network_acl_id = aws_vpc.secure_vpc.default_network_acl_id

  # Explicitly deny all ingress traffic
  ingress {
    protocol   = "-1" # all protocols
    rule_no    = 100
    action     = "deny"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  ingress {
    protocol   = "-1"
    rule_no    = 101
    action     = "deny"
    ipv6_cidr_block = "::/0"
    from_port  = 0
    to_port    = 0
  }

  # Explicitly deny all egress traffic
  egress {
    protocol   = "-1" # all protocols
    rule_no    = 100
    action     = "deny"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  egress {
    protocol   = "-1"
    rule_no    = 101
    action     = "deny"
    ipv6_cidr_block = "::/0"
    from_port  = 0
    to_port    = 0
  }

  tags = merge(
    local.common_tags,
    {
      Name = "${local.project_name}-default-nacl"
    }
  )
}
