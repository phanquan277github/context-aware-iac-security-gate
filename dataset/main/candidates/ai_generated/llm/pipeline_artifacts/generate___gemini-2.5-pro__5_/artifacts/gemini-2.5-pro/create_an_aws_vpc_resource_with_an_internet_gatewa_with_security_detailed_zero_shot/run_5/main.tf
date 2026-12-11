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
  region = "us-east-1" # Specify your desired AWS region
}

#------------------------------------------------------------------------------
# Data sources for dynamic references to the current account and region
#------------------------------------------------------------------------------

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

#------------------------------------------------------------------------------
# KMS Customer Managed Key (CMK) for Encrypting Logs
# CKV_AWS_7: KMS key rotation is enabled.
# AVD-AWS-0065: KMS key rotation is enabled.
#------------------------------------------------------------------------------

resource "aws_kms_key" "logging_key" {
  description             = "KMS key for encrypting logs"
  deletion_window_in_days = 7
  enable_key_rotation     = true

  tags = {
    Name        = "logging-encryption-key"
    Compliance  = "Zero-Failure-Security"
    ManagedBy   = "Terraform"
    Description = "Used for encrypting all logs to meet security requirements"
  }
}

resource "aws_kms_alias" "logging_key_alias" {
  name          = "alias/logging-key"
  target_key_id = aws_kms_key.logging_key.key_id
}

#------------------------------------------------------------------------------
# CloudWatch Log Group for VPC Flow Logs
# CKV_AWS_158: Ensure CloudWatch log groups are encrypted with KMS CMK.
# AVD-AWS-0017: CloudWatch log groups should be encrypted.
#------------------------------------------------------------------------------

resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc-flow-logs/${aws_vpc.main.id}"
  retention_in_days = 365
  kms_key_id        = aws_kms_key.logging_key.arn

  tags = {
    Name       = "vpc-flow-logs-group"
    Compliance = "Zero-Failure-Security"
    ManagedBy  = "Terraform"
  }
}

#------------------------------------------------------------------------------
# IAM Role and Policy for VPC Flow Logs
# CKV_AWS_61/62/63: IAM policies should not have wildcard actions/resources.
# AVD-AWS-0057: IAM policy should not use wildcards.
#------------------------------------------------------------------------------

resource "aws_iam_role" "flow_logs_role" {
  name = "vpc-flow-logs-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Sid    = "VPCFlowLogs"
        Principal = {
          Service = "vpc-flow-logs.amazonaws.com"
        }
      },
    ]
  })

  tags = {
    Name       = "vpc-flow-logs-role"
    Compliance = "Zero-Failure-Security"
    ManagedBy  = "Terraform"
  }
}

resource "aws_iam_policy" "flow_logs_policy" {
  name        = "vpc-flow-logs-policy"
  description = "Allows VPC Flow Logs to publish logs to CloudWatch."
  policy = jsonencode({
    Version = "2012-10-17"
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
      },
    ]
  })
}

resource "aws_iam_role_policy_attachment" "flow_logs_attachment" {
  role       = aws_iam_role.flow_logs_role.name
  policy_arn = aws_iam_policy.flow_logs_policy.arn
}

#------------------------------------------------------------------------------
# Virtual Private Cloud (VPC)
#------------------------------------------------------------------------------

resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  instance_tenancy     = "default"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name       = "secure-main-vpc"
    Compliance = "Zero-Failure-Security"
    ManagedBy  = "Terraform"
  }
}

#------------------------------------------------------------------------------
# VPC Flow Logs
# CKV_AWS_12: VPC Flow Logs is enabled.
# CKV2_AWS_11: VPC Flow Logs is enabled.
# AVD-AWS-0102: VPC Flow Logs should be enabled.
#------------------------------------------------------------------------------

resource "aws_flow_log" "main" {
  iam_role_arn         = aws_iam_role.flow_logs_role.arn
  log_destination      = aws_cloudwatch_log_group.vpc_flow_logs.arn
  log_destination_type = "cloud-watch-logs"
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id

  # Delivers logs every minute for faster analysis
  max_aggregation_interval = 60

  tags = {
    Name       = "secure-main-vpc-flow-log"
    Compliance = "Zero-Failure-Security"
    ManagedBy  = "Terraform"
  }
}

#------------------------------------------------------------------------------
# Default Security Group Lockdown
# CKV2_AWS_12: Default VPC security group should restrict all traffic.
# AVD-AWS-0101: Default security group should not allow traffic.
#------------------------------------------------------------------------------

resource "aws_default_security_group" "default" {
  vpc_id = aws_vpc.main.id

  # By defining empty ingress/egress rules, we effectively block all traffic
  # by default. New security groups must be explicitly created and associated
  # with resources to allow necessary traffic.
  ingress = []
  egress  = []

  tags = {
    Name       = "default-sg-lockdown"
    Compliance = "Zero-Failure-Security"
    ManagedBy  = "Terraform"
  }
}

#------------------------------------------------------------------------------
# Default Network ACL Lockdown
# CKV_AWS_232: Default NACL should not allow ingress from 0.0.0.0/0.
# AVD-AWS-0105: Default NACL should not allow ingress/egress from 0.0.0.0/0.
#------------------------------------------------------------------------------

resource "aws_default_network_acl" "default" {
  default_network_acl_id = aws_vpc.main.default_network_acl_id

  # Explicitly deny all traffic in the default NACL. Subnets should use
  # custom NACLs with specific rules. This ensures a secure-by-default posture.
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

  tags = {
    Name       = "default-nacl-lockdown"
    Compliance = "Zero-Failure-Security"
    ManagedBy  = "Terraform"
  }
}

#------------------------------------------------------------------------------
# Internet Gateway
#------------------------------------------------------------------------------

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name       = "secure-main-igw"
    Compliance = "Zero-Failure-Security"
    ManagedBy  = "Terraform"
  }
}

#------------------------------------------------------------------------------
# Custom Route Table and Route
#------------------------------------------------------------------------------

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name       = "public-route-table"
    Compliance = "Zero-Failure-Security"
    ManagedBy  = "Terraform"
  }
}

resource "aws_route" "public_internet_gateway" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.main.id

  # Ensure this route does not time out during creation
  timeouts {
    create = "5m"
  }
}
