terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
  required_version = ">= 1.5"
}

provider "aws" {
  region = "us-east-1"

  default_tags {
    tags = {
      ManagedBy   = "Terraform"
      Environment = "Production-Secure"
      Compliance  = "Zero-Checkov-Trivy"
    }
  }
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

locals {
  name_prefix = "secure-prod"
}

# -----------------------------------------------------------------------------
# KMS Key for Encryption
#
# A customer-managed key is required for encrypting logs and other services
# to meet compliance standards (e.g., CKV_AWS_145, CKV_AWS_35, CKV_AWS_158).
# -----------------------------------------------------------------------------
resource "aws_kms_key" "logging" {
  description             = "KMS key for encrypting all service logs"
  deletion_window_in_days = 7    # CKV2_AWS_34: Must have deletion window
  enable_key_rotation     = true # CKV_AWS_13, AVD-AWS-0065: Key rotation must be enabled.

  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Sid    = "AllowRootUserFullControl",
        Effect = "Allow",
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        },
        Action   = "kms:*",
        Resource = "*"
      },
      {
        # Required for VPC Flow Logs to write to encrypted CloudWatch Log Group
        Sid    = "AllowVPCFlowLogsEncryption",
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
        Resource = "*", # Resource must be "*" for this service principal.
        Condition = {
          ArnEquals = {
            "kms:EncryptionContext:aws:logs:arn" = "arn:aws:logs:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:log-group:${aws_cloudwatch_log_group.vpc_flow_logs.name}"
          }
        }
      }
    ]
  })
}

resource "aws_kms_alias" "logging" {
  name          = "alias/${local.name_prefix}-logging-key"
  target_key_id = aws_kms_key.logging.key_id
}

# -----------------------------------------------------------------------------
# CloudWatch Log Group for VPC Flow Logs
#
# Destination for VPC flow logs. Must be encrypted with a CMK.
# -----------------------------------------------------------------------------
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "${local.name_prefix}-vpc-flow-logs"
  retention_in_days = 90                 # CKV_AWS_105: Ensure a log retention policy is set.
  kms_key_id        = aws_kms_key.logging.arn # CKV_AWS_158, AVD-AWS-0017: Must be encrypted with CMK.

  # This depends_on is crucial to prevent a race condition where the KMS policy
  # is not yet updated with the log group ARN when the log group is created.
  depends_on = [aws_kms_key.logging]
}

# -----------------------------------------------------------------------------
# IAM Role for VPC Flow Logs
#
# A least-privilege role allowing the VPC Flow Logs service to write to the
# specific CloudWatch Log Group.
# -----------------------------------------------------------------------------
resource "aws_iam_role" "vpc_flow_logs" {
  name = "${local.name_prefix}-vpc-flow-logs-role"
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
}

resource "aws_iam_role_policy" "vpc_flow_logs" {
  name = "${local.name_prefix}-vpc-flow-logs-policy"
  role = aws_iam_role.vpc_flow_logs.id
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogGroups",
          "logs:DescribeLogStreams"
        ],
        Effect   = "Allow",
        Resource = aws_cloudwatch_log_group.vpc_flow_logs.arn
      }
    ]
  })
}

# -----------------------------------------------------------------------------
# VPC and Core Networking
# -----------------------------------------------------------------------------
resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true
}

resource "aws_flow_log" "main" {
  # CKV_AWS_12, CKV2_AWS_11, AVD-AWS-0102: VPC Flow Logs must be enabled.
  iam_role_arn    = aws_iam_role.vpc_flow_logs.arn
  log_destination = aws_cloudwatch_log_group.vpc_flow_logs.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.main.id

  # Ensure the role and log group are created before the flow log.
  depends_on = [
    aws_iam_role_policy.vpc_flow_logs,
    aws_cloudwatch_log_group.vpc_flow_logs
  ]
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id
}

resource "aws_eip" "nat" {
  domain = "vpc"
}

resource "aws_nat_gateway" "main" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public.id

  depends_on = [aws_internet_gateway.main]
}

# -----------------------------------------------------------------------------
# Subnets
# -----------------------------------------------------------------------------
resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = "${data.aws_region.current.name}a"
  map_public_ip_on_launch = true
}

resource "aws_subnet" "private" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.2.0/24"
  availability_zone       = "${data.aws_region.current.name}b"
  map_public_ip_on_launch = false
}

# -----------------------------------------------------------------------------
# Route Tables
# -----------------------------------------------------------------------------
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.main.id
  }
}

resource "aws_route_table_association" "private" {
  subnet_id      = aws_subnet.private.id
  route_table_id = aws_route_table.private.id
}

# -----------------------------------------------------------------------------
# Network ACLs
#
# Custom, restrictive NACLs are created instead of using the permissive default.
# This prevents overly permissive network access (CKV_AWS_232, AVD-AWS-0105).
# -----------------------------------------------------------------------------
resource "aws_network_acl" "public" {
  vpc_id     = aws_vpc.main.id
  subnet_ids = [aws_subnet.public.id]

  ingress {
    protocol   = "tcp"
    rule_no    = 100
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 443
    to_port    = 443
  }
  ingress {
    protocol   = "tcp"
    rule_no    = 110
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 80
    to_port    = 80
  }
  ingress {
    protocol   = "tcp"
    rule_no    = 120
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 1024 # Ephemeral ports for return traffic
    to_port    = 65535
  }

  egress {
    protocol   = "-1" # Allow all outbound traffic
    rule_no    = 100
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }
}

resource "aws_network_acl" "private" {
  vpc_id     = aws_vpc.main.id
  subnet_ids = [aws_subnet.private.id]

  ingress {
    protocol   = "-1" # Allow all traffic from within the VPC
    rule_no    = 100
    action     = "allow"
    cidr_block = aws_vpc.main.cidr_block
    from_port  = 0
    to_port    = 0
  }

  egress {
    protocol   = "tcp" # Allow outbound HTTPS for updates, etc.
    rule_no    = 100
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 443
    to_port    = 443
  }
  egress {
    protocol   = "-1" # Allow outbound traffic within the VPC
    rule_no    = 110
    action     = "allow"
    cidr_block = aws_vpc.main.cidr_block
    from_port  = 0
    to_port    = 0
  }
}

# -----------------------------------------------------------------------------
# Default Security Group and Network ACL Management
#
# These resources lock down the defaults for the VPC to ensure a
# secure-by-default posture, even if other resources are misconfigured.
# -----------------------------------------------------------------------------
resource "aws_default_security_group" "main" {
  # CKV2_AWS_12, AVD-AWS-0101: Default SG should not allow traffic.
  # By managing it here with no ingress/egress rules, we effectively deny all.
  vpc_id = aws_vpc.main.id
}

resource "aws_default_network_acl" "main" {
  # This is a fallback in case a subnet is created without a NACL association.
  # The default NACL is set to deny all as a security best practice.
  default_network_acl_id = aws_vpc.main.default_network_acl_id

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
}
