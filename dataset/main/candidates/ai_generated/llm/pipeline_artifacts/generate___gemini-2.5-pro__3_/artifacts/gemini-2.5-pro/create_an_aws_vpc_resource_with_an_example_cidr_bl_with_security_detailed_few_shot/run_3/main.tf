provider "aws" {
  region = "us-east-1"
}

locals {
  # Define the region in a central place for consistency
  aws_region = "us-east-1"
}

data "aws_caller_identity" "current" {}
data "aws_partition" "current" {}

# KMS Key for encrypting logs, with rotation enabled
resource "aws_kms_key" "vpc_flow_logs_key" {
  description             = "KMS key for encrypting VPC flow logs"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  tags = {
    Name = "vpc-flow-logs-key"
  }
}

# Restrictive KMS Key Policy
resource "aws_kms_key_policy" "vpc_flow_logs_key_policy" {
  key_id = aws_kms_key.vpc_flow_logs_key.id
  policy = jsonencode({
    Version = "2012-10-17",
    Id      = "vpc-flow-logs-key-policy",
    Statement = [
      {
        Sid    = "Enable IAM User Permissions",
        Effect = "Allow",
        Principal = {
          AWS = "arn:${data.aws_partition.current.partition}:iam::${data.aws_caller_identity.current.account_id}:root"
        },
        Action   = "kms:*",
        Resource = "*"
      },
      {
        Sid    = "AllowCloudWatchLogs",
        Effect = "Allow",
        Principal = {
          Service = "logs.${local.aws_region}.amazonaws.com"
        },
        Action = [
          "kms:Encrypt*",
          "kms:Decrypt*",
          "kms:ReEncrypt*",
          "kms:GenerateDataKey*",
          "kms:Describe*"
        ],
        Resource = "*",
        Condition = {
          ArnEquals = {
            "kms:EncryptionContext:aws:logs:log-group-arn" = "arn:${data.aws_partition.current.partition}:logs:${local.aws_region}:${data.aws_caller_identity.current.account_id}:log-group:${aws_cloudwatch_log_group.vpc_flow_logs.name}"
          }
        }
      }
    ]
  })
}

# CloudWatch Log Group for VPC Flow Logs with encryption and retention
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc/flow-logs/secure-main-vpc"
  retention_in_days = 365
  kms_key_id        = aws_kms_key.vpc_flow_logs_key.arn
  tags = {
    Name = "vpc-flow-logs"
  }
}

# IAM Role for VPC Flow Logs with least privilege
resource "aws_iam_role" "vpc_flow_logs_role" {
  name = "vpc-flow-logs-role"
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
  tags = {
    Name = "vpc-flow-logs-role"
  }
}

resource "aws_iam_role_policy" "vpc_flow_logs_policy" {
  name = "vpc-flow-logs-policy"
  role = aws_iam_role.vpc_flow_logs_role.id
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

# Main VPC Resource with DNS support and IPv6 enabled
resource "aws_vpc" "main" {
  cidr_block                       = "10.0.0.0/16"
  instance_tenancy                 = "default"
  enable_dns_support               = true
  enable_dns_hostnames             = true
  assign_generated_ipv6_cidr_block = true

  tags = {
    Name = "secure-main-vpc"
  }
}

# VPC Flow Log enabled for all traffic
resource "aws_flow_log" "main" {
  iam_role_arn         = aws_iam_role.vpc_flow_logs_role.arn
  log_destination      = aws_cloudwatch_log_group.vpc_flow_logs.arn
  log_destination_type = "cloud-watch-logs"
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id
  log_format           = "$${version} $${account-id} $${interface-id} $${srcaddr} $${dstaddr} $${srcport} $${dstport} $${protocol} $${packets} $${bytes} $${start} $${end} $${action} $${log-status} $${vpc-id} $${subnet-id} $${instance-id} $${tcp-flags} $${type} $${pkt-srcaddr} $${pkt-dstaddr} $${region} $${az-id} $${sublocation-type} $${sublocation-id} $${pkt-src-aws-service} $${pkt-dst-aws-service} $${flow-direction} $${traffic-path}"
  max_aggregation_interval = 60

  depends_on = [
    aws_iam_role_policy.vpc_flow_logs_policy
  ]
}

# Manage the default Security Group to remove all rules
resource "aws_default_security_group" "default" {
  vpc_id = aws_vpc.main.id

  # No ingress rules are defined, ensuring no inbound access by default.
  ingress = []

  # Remove all default egress rules to enforce explicit outbound rules.
  egress = []

  tags = {
    Name = "secure-default-sg-deny-all"
  }
}

# Manage the default Network ACL to be deny-all by default for security
resource "aws_default_network_acl" "default" {
  default_network_acl_id = aws_vpc.main.default_network_acl_id

  # Replace default allow-all rules with explicit deny-all.
  ingress = [
    {
      protocol   = "-1"
      rule_no    = 32767
      action     = "deny"
      cidr_block = "0.0.0.0/0"
      from_port  = 0
      to_port    = 0
    },
    {
      protocol        = "-1"
      rule_no         = 32766
      action          = "deny"
      ipv6_cidr_block = "::/0"
      from_port       = 0
      to_port         = 0
    }
  ]

  egress = [
    {
      protocol   = "-1"
      rule_no    = 32767
      action     = "deny"
      cidr_block = "0.0.0.0/0"
      from_port  = 0
      to_port    = 0
    },
    {
      protocol        = "-1"
      rule_no         = 32766
      action          = "deny"
      ipv6_cidr_block = "::/0"
      from_port       = 0
      to_port         = 0
    }
  ]

  tags = {
    Name = "secure-default-nacl-deny-all"
  }
}
