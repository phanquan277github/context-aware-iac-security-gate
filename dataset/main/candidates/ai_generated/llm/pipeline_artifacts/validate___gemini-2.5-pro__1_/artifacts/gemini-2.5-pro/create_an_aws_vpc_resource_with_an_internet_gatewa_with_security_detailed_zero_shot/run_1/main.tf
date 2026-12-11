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

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

#------------------------------------------------------------------------------
# KMS Key for Encrypting Logs
# CKV_AWS_1: "Ensure KMS key rotation is enabled"
# AVD-AWS-0065: "A KMS key is not configured to auto-rotate."
#------------------------------------------------------------------------------
resource "aws_kms_key" "logging_key" {
  description             = "KMS CMK for encrypting all service logs"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  tags = {
    Name = "secure-logging-key"
  }
}

resource "aws_kms_alias" "logging_key" {
  name          = "alias/secure-logging-key"
  target_key_id = aws_kms_key.logging_key.key_id
}

#------------------------------------------------------------------------------
# CloudWatch Log Group for VPC Flow Logs
# CKV_AWS_158: "Ensure CloudWatch Log group is encrypted"
# AVD-AWS-0017: "Cloudwatch log group should be encrypted."
#------------------------------------------------------------------------------
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc/secure-vpc-flow-logs"
  retention_in_days = 365
  kms_key_id        = aws_kms_key.logging_key.arn
  tags = {
    Name = "secure-vpc-flow-logs"
  }
}

#------------------------------------------------------------------------------
# IAM Role and Policy for VPC Flow Logs
# Adheres to least privilege principles, avoiding wildcards.
# CKV_AWS_61/62/63: No wildcard actions/resources
# AVD-AWS-0057: "IAM policy document has wildcard action(s) and resource(s)."
#------------------------------------------------------------------------------
resource "aws_iam_role" "vpc_flow_logs" {
  name        = "vpc-flow-logs-role"
  description = "IAM Role for VPC Flow Logs to publish to CloudWatch"

  assume_role_policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [
      {
        Effect    = "Allow"
        Principal = {
          Service = "vpc-flow-logs.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      },
    ]
  })
  tags = {
    Name = "vpc-flow-logs-role"
  }
}

resource "aws_iam_role_policy" "vpc_flow_logs" {
  name = "vpc-flow-logs-policy"
  role = aws_iam_role.vpc_flow_logs.id

  policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [
      {
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogGroups",
          "logs:DescribeLogStreams"
        ]
        Effect   = "Allow"
        Resource = aws_cloudwatch_log_group.vpc_flow_logs.arn
      },
    ]
  })
}

#------------------------------------------------------------------------------
# VPC and associated resources
#------------------------------------------------------------------------------
resource "aws_vpc" "secure_vpc" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "secure-vpc"
  }
}

#------------------------------------------------------------------------------
# VPC Flow Logs
# CKV_AWS_12, CKV2_AWS_11: "Ensure VPC flow logging is enabled"
# AVD-AWS-0102: "VPC flow logs is not enabled."
#------------------------------------------------------------------------------
resource "aws_flow_log" "secure_vpc_flow_log" {
  iam_role_arn         = aws_iam_role.vpc_flow_logs.arn
  log_destination      = aws_cloudwatch_log_group.vpc_flow_logs.arn
  log_destination_type = "cloud-watch-logs"
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.secure_vpc.id
  log_format = "$${version} $${account-id} $${interface-id} $${srcaddr} $${dstaddr} $${srcport} $${dstport} $${protocol} $${packets} $${bytes} $${start} $${end} $${action} $${log-status} $${vpc-id} $${subnet-id} $${instance-id} $${tcp-flags} $${type} $${pkt-srcaddr} $${pkt-dstaddr} $${region} $${az-id} $${sublocation-type} $${sublocation-id} $${pkt-src-aws-service} $${pkt-dst-aws-service} $${flow-direction} $${traffic-path}"

  tags = {
    Name = "secure-vpc-flow-log"
  }
}

#------------------------------------------------------------------------------
# Internet Gateway and Routing
#------------------------------------------------------------------------------
resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.secure_vpc.id

  tags = {
    Name = "secure-igw"
  }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.secure_vpc.id

  tags = {
    Name = "secure-public-rt"
  }
}

resource "aws_route" "internet_access" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.main.id

  # This depends on the IGW being attached to the VPC
  depends_on = [aws_internet_gateway.main]
}

#------------------------------------------------------------------------------
# Default Security Group Lockdown
# CKV2_AWS_12: "Ensure the default security group of VPC does not allow traffic"
# AVD-AWS-0101: "Default security group allows traffic."
#------------------------------------------------------------------------------
resource "aws_default_security_group" "default" {
  vpc_id = aws_vpc.secure_vpc.id

  # By defining empty ingress and egress rules, we remove the default rules.
  ingress = []
  egress  = []

  tags = {
    Name = "secure-vpc-default-sg-lockdown"
  }
}

#------------------------------------------------------------------------------
# Default Network ACL Lockdown
# CKV_AWS_232: "Ensure that the default network ACL is not configured to allow all traffic."
# AVD-AWS-0105: "Default NACL allows all traffic."
#------------------------------------------------------------------------------
resource "aws_default_network_acl" "default" {
  default_network_acl_id = aws_vpc.secure_vpc.default_network_acl_id

  # Explicitly deny all traffic by overriding the default allow rules
  # with explicit deny rules.
  egress = [
    {
      protocol   = "-1"
      rule_no    = 100
      action     = "deny"
      cidr_block = "0.0.0.0/0"
      from_port  = 0
      to_port    = 0
    }
  ]
  ingress = [
    {
      protocol   = "-1"
      rule_no    = 100
      action     = "deny"
      cidr_block = "0.0.0.0/0"
      from_port  = 0
      to_port    = 0
    }
  ]

  tags = {
    Name = "secure-vpc-default-nacl-lockdown"
  }
}
