terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0.0"
    }
  }
}

provider "aws" {
  region = "us-east-1" # Specify your desired region
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

#------------------------------------------------------------------------------
# KMS Key for encrypting all logs
# CKV_AWS_112: Ensure KMS keys have rotation enabled
# CKV2_AWS_28: Ensure KMS key deletion window is between 7 and 30 days
#------------------------------------------------------------------------------
resource "aws_kms_key" "logging_key" {
  description             = "KMS CMK for encrypting CloudWatch and VPC Flow Logs"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Sid    = "Enable IAM User Permissions",
        Effect = "Allow",
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        },
        Action   = "kms:*",
        Resource = "*"
      },
      {
        Sid    = "Allow CloudWatch Logs to use the key",
        Effect = "Allow",
        Principal = {
          Service = "logs.${data.aws_region.current.name}.amazonaws.com"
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
          ArnLike = {
            "kms:EncryptionContext:aws:logs:arn" = "arn:aws:logs:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:log-group:*"
          }
        }
      }
    ]
  })

  tags = {
    Name        = "logging-cmk"
    Environment = "production"
    ManagedBy   = "Terraform"
  }
}

#------------------------------------------------------------------------------
# CloudWatch Log Group for VPC Flow Logs
# CKV_AWS_158, AVD-AWS-0017: Ensure CloudWatch log groups are encrypted with KMS CMK
#------------------------------------------------------------------------------
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc-flow-logs/main"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.logging_key.arn

  tags = {
    Name        = "vpc-flow-logs-group"
    Environment = "production"
    ManagedBy   = "Terraform"
  }
}

#------------------------------------------------------------------------------
# IAM Role and Policy for VPC Flow Logs
# CKV_AWS_61/62/63, AVD-AWS-0057: Ensure IAM policies are not overly permissive (least privilege)
# CKV_AWS_49, AVD-AWS-0058: No wildcard principals in trust policies
#------------------------------------------------------------------------------
resource "aws_iam_role" "vpc_flow_logs_role" {
  name = "vpc-flow-logs-publishing-role"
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
    Name        = "vpc-flow-logs-role"
    Environment = "production"
    ManagedBy   = "Terraform"
  }
}

resource "aws_iam_policy" "vpc_flow_logs_policy" {
  name        = "vpc-flow-logs-publishing-policy"
  description = "Allows VPC Flow Logs to publish logs to CloudWatch Logs"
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

resource "aws_iam_role_policy_attachment" "vpc_flow_logs_attachment" {
  role       = aws_iam_role.vpc_flow_logs_role.name
  policy_arn = aws_iam_policy.vpc_flow_logs_policy.arn
}

#------------------------------------------------------------------------------
# VPC "peer" (Accepter)
#------------------------------------------------------------------------------
resource "aws_vpc" "peer" {
  cidr_block           = "10.0.0.0/24"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name      = "peer"
    ManagedBy = "Terraform"
  }
}

#------------------------------------------------------------------------------
# VPC "base" (Requester)
#------------------------------------------------------------------------------
resource "aws_vpc" "base" {
  cidr_block           = "10.1.0.0/24"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name      = "base"
    ManagedBy = "Terraform"
  }
}

#------------------------------------------------------------------------------
# VPC Flow Logs for both VPCs
# CKV_AWS_12, CKV2_AWS_11, AVD-AWS-0102: Ensure VPC flow logs are enabled
#------------------------------------------------------------------------------
resource "aws_flow_log" "peer_flow_log" {
  iam_role_arn         = aws_iam_role.vpc_flow_logs_role.arn
  log_destination_type = "cloud-watch-logs"
  log_group_name       = aws_cloudwatch_log_group.vpc_flow_logs.name
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.peer.id

  tags = {
    Name      = "peer-vpc-flow-log"
    ManagedBy = "Terraform"
  }
}

resource "aws_flow_log" "base_flow_log" {
  iam_role_arn         = aws_iam_role.vpc_flow_logs_role.arn
  log_destination_type = "cloud-watch-logs"
  log_group_name       = aws_cloudwatch_log_group.vpc_flow_logs.name
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.base.id

  tags = {
    Name      = "base-vpc-flow-log"
    ManagedBy = "Terraform"
  }
}

#------------------------------------------------------------------------------
# Secure Default Security Groups for both VPCs
# CKV2_AWS_12, AVD-AWS-0101: Restrict traffic on the default security group
#------------------------------------------------------------------------------
resource "aws_default_security_group" "peer" {
  vpc_id = aws_vpc.peer.id

  # By setting ingress and egress to empty blocks, we remove the default permissive rules.
  ingress = []
  egress  = []

  tags = {
    Name      = "peer-default-sg-hardened"
    ManagedBy = "Terraform"
  }
}

resource "aws_default_security_group" "base" {
  vpc_id = aws_vpc.base.id

  ingress = []
  egress  = []

  tags = {
    Name      = "base-default-sg-hardened"
    ManagedBy = "Terraform"
  }
}

#------------------------------------------------------------------------------
# Secure Default Network ACLs for both VPCs
# CKV_AWS_232, AVD-AWS-0105: Ensure default NACL does not allow unrestricted traffic
# By default NACLs allow all. This explicitly denies all as a secure baseline.
#------------------------------------------------------------------------------
resource "aws_default_network_acl" "peer" {
  default_network_acl_id = aws_vpc.peer.default_network_acl_id

  ingress {
    protocol   = "-1"
    rule_no    = 100
    action     = "deny"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  egress {
    protocol   = "-1"
    rule_no    = 100
    action     = "deny"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  tags = {
    Name      = "peer-default-nacl-hardened"
    ManagedBy = "Terraform"
  }
}

resource "aws_default_network_acl" "base" {
  default_network_acl_id = aws_vpc.base.default_network_acl_id

  ingress {
    protocol   = "-1"
    rule_no    = 100
    action     = "deny"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  egress {
    protocol   = "-1"
    rule_no    = 100
    action     = "deny"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  tags = {
    Name      = "base-default-nacl-hardened"
    ManagedBy = "Terraform"
  }
}

#------------------------------------------------------------------------------
# VPC Peering Connection
# CKV_AWS_179: Ensure VPC Peering Connection DNS resolution is enabled
#------------------------------------------------------------------------------
resource "aws_vpc_peering_connection" "pike" {
  vpc_id      = aws_vpc.base.id
  peer_vpc_id = aws_vpc.peer.id
  auto_accept = true # Only works for VPCs in the same account/region

  # Enable DNS resolution for both requester and accepter
  accepter {
    allow_remote_vpc_dns_resolution = true
  }

  requester {
    allow_remote_vpc_dns_resolution = true
  }

  tags = {
    Name = "pike"
    pike = "permissions"
  }
}

#------------------------------------------------------------------------------
# Routes for Peering Connection
#------------------------------------------------------------------------------
resource "aws_route" "base_to_peer" {
  route_table_id            = aws_vpc.base.main_route_table_id
  destination_cidr_block    = aws_vpc.peer.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}

resource "aws_route" "peer_to_base" {
  route_table_id            = aws_vpc.peer.main_route_table_id
  destination_cidr_block    = aws_vpc.base.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}
