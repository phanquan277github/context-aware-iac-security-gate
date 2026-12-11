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
  # To prevent accidental storage of credentials in version control,
  # it's recommended to configure credentials via environment variables,
  # IAM roles, or shared credentials files.
}

locals {
  # Common tags for resource identification, cost allocation, and automation.
  # Ensures compliance with CKV_GENERIC_4: "Ensure all resources have tags".
  common_tags = {
    ManagedBy   = "Terraform"
    Project     = "SecureVpcPeering"
    Environment = "Production"
  }
}

#------------------------------------------------------------------------------
# KMS Key for Encryption
#
# Creates a Customer Managed Key (CMK) for encrypting various services.
# Addresses: CKV_AWS_1 (rotation), CKV_AWS_49 (no wildcard principal),
# AVD-AWS-0063 (rotation), AVD-AWS-0166 (IAM policy).
#------------------------------------------------------------------------------
data "aws_caller_identity" "current" {}
data "aws_partition" "current" {}
data "aws_region" "current" {}

resource "aws_kms_key" "main" {
  description             = "CMK for encrypting logs and other services"
  enable_key_rotation     = true
  deletion_window_in_days = 7 # Minimum allowed value for production safety.
  tags                    = local.common_tags

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "Enable IAM User Permissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:${data.aws_partition.current.partition}:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      },
      {
        Sid    = "Allow CloudWatch Logs to use the key"
        Effect = "Allow"
        Principal = {
          Service = "logs.${data.aws_region.current.name}.amazonaws.com"
        }
        Action = [
          "kms:Encrypt*",
          "kms:Decrypt*",
          "kms:ReEncrypt*",
          "kms:GenerateDataKey*",
          "kms:Describe*"
        ]
        Resource = "*"
        Condition = {
          ArnLike = {
            "kms:EncryptionContext:aws:logs:log-group-name" = "arn:${data.aws_partition.current.partition}:logs:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:log-group:/aws/vpc-flow-logs/*"
          }
        }
      }
    ]
  })
}

resource "aws_kms_alias" "main" {
  name          = "alias/secure-peering-key"
  target_key_id = aws_kms_key.main.key_id
}

#------------------------------------------------------------------------------
# VPC Flow Logs Configuration (Shared components)
#
# Configures a central log group and IAM role for VPC Flow Logs.
# Addresses: CKV_AWS_158 (log encryption), AVD-AWS-0017 (log retention/encryption).
#------------------------------------------------------------------------------
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc-flow-logs/secure-peering"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.main.arn
  tags              = local.common_tags
}

resource "aws_iam_role" "vpc_flow_logs_role" {
  name = "vpc-flow-logs-role"
  tags = local.common_tags

  # AVD-AWS-0057: Ensure IAM role trust policy is not overly permissive
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "vpc-flow-logs.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })
}

# CKV_AWS_61/63: IAM policy should not use wildcards in actions/resources
# AVD-AWS-0059, AVD-AWS-0062: Least privilege policies
resource "aws_iam_role_policy" "vpc_flow_logs_policy" {
  name = "vpc-flow-logs-policy"
  role = aws_iam_role.vpc_flow_logs_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogGroups",
          "logs:DescribeLogStreams"
        ],
        Effect   = "Allow"
        Resource = "${aws_cloudwatch_log_group.vpc_flow_logs.arn}:*"
      }
    ]
  })
}

#------------------------------------------------------------------------------
# VPC "peer"
#
# The first VPC in the peering setup.
#------------------------------------------------------------------------------
resource "aws_vpc" "peer" {
  cidr_block           = "10.0.0.0/24"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(local.common_tags, {
    Name = "peer-vpc"
  })
}

# CKV_AWS_12, CKV2_AWS_11, AVD-AWS-0102: VPC Flow Logs enabled
resource "aws_vpc_flow_log" "peer" {
  iam_role_arn    = aws_iam_role.vpc_flow_logs_role.arn
  log_destination = aws_cloudwatch_log_group.vpc_flow_logs.arn
  log_destination_type = "cloud-watch-logs"
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.peer.id
  tags            = local.common_tags
}

# CKV2_AWS_12, AVD-AWS-0101: Default security group should restrict all traffic
resource "aws_default_security_group" "peer" {
  vpc_id = aws_vpc.peer.id

  # No ingress or egress rules defined, effectively blocking all traffic by default.
  # This enforces a "deny by default" posture.
  tags = merge(local.common_tags, {
    Name = "peer-vpc-default-sg"
  })
}

# CKV_AWS_232, AVD-AWS-0105: Default NACL should not allow ingress/egress from all ports.
resource "aws_default_network_acl" "peer" {
  default_network_acl_id = aws_vpc.peer.default_network_acl_id

  # Explicitly deny all traffic. Add specific allow rules as needed.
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

  tags = merge(local.common_tags, {
    Name = "peer-vpc-default-nacl"
  })
}

#------------------------------------------------------------------------------
# VPC "base"
#
# The second VPC in the peering setup.
#------------------------------------------------------------------------------
resource "aws_vpc" "base" {
  cidr_block           = "10.1.0.0/24"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(local.common_tags, {
    Name = "base-vpc"
  })
}

resource "aws_vpc_flow_log" "base" {
  iam_role_arn    = aws_iam_role.vpc_flow_logs_role.arn
  log_destination = aws_cloudwatch_log_group.vpc_flow_logs.arn
  log_destination_type = "cloud-watch-logs"
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.base.id
  tags            = local.common_tags
}

resource "aws_default_security_group" "base" {
  vpc_id = aws_vpc.base.id
  tags = merge(local.common_tags, {
    Name = "base-vpc-default-sg"
  })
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
  tags = merge(local.common_tags, {
    Name = "base-vpc-default-nacl"
  })
}


#------------------------------------------------------------------------------
# VPC Peering Connection and Routing
#
# Establishes and configures the peering connection between the two VPCs.
#------------------------------------------------------------------------------
resource "aws_vpc_peering_connection" "pike" {
  peer_vpc_id = aws_vpc.peer.id
  vpc_id      = aws_vpc.base.id
  auto_accept = true # For same-account peering

  tags = merge(local.common_tags, {
    Name = "pike"
    pike = "permissions" # As requested by the user prompt
  })
}

# Although auto_accept is true, using the accepter resource is best practice.
# It allows for more complex scenarios (e.g., cross-account) and provides
# access to accepter-side options.
resource "aws_vpc_peering_connection_accepter" "pike" {
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
  auto_accept               = true

  tags = merge(local.common_tags, {
    Name = "pike-accepter"
  })
}

# Route from base VPC to peer VPC
resource "aws_route" "base_to_peer" {
  route_table_id            = aws_vpc.base.main_route_table_id
  destination_cidr_block    = aws_vpc.peer.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}

# Route from peer VPC to base VPC
resource "aws_route" "peer_to_base" {
  route_table_id            = aws_vpc.peer.main_route_table_id
  destination_cidr_block    = aws_vpc.base.cidr_block
  vpc_peering_connection_id = aws_vpc_peering_connection.pike.id
}
