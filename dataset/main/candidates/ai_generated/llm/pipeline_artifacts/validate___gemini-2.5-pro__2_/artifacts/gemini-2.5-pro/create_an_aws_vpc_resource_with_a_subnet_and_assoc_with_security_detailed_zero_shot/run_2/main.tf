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

locals {
  name_prefix = "secure-vpc"
  tags = {
    Terraform   = "true"
    Environment = "production"
    Project     = "secure-networking"
  }
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

#------------------------------------------------------------------------------
# KMS Key for Encrypting Logs
# CKV_AWS_7: KMS key rotation is enabled
# AVD-AWS-0065: KMS key rotation is enabled
#------------------------------------------------------------------------------
resource "aws_kms_key" "logs_key" {
  description             = "KMS CMK for encrypting CloudWatch and other logs"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  tags                    = local.tags
}

#------------------------------------------------------------------------------
# CloudWatch Log Group for VPC Flow Logs
# CKV_AWS_158: CloudWatch Log Group is encrypted with a CMK
# AVD-AWS-0017: CloudWatch Log Group is encrypted with a CMK
#------------------------------------------------------------------------------
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc/${local.name_prefix}-flow-logs"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.logs_key.arn
  tags              = local.tags
}

#------------------------------------------------------------------------------
# IAM Role and Policy for VPC Flow Logs
# CKV_AWS_49, AVD-AWS-0057: No wildcard principals in IAM trust policies
# CKV_AWS_61/62/63, AVD-AWS-0058/59/60: No wildcard actions/resources in IAM policies
#------------------------------------------------------------------------------
resource "aws_iam_role" "vpc_flow_logs" {
  name               = "${local.name_prefix}-flow-logs-role"
  description        = "IAM Role for VPC Flow Logs to publish to CloudWatch"
  assume_role_policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [
      {
        Effect    = "Allow"
        Action    = "sts:AssumeRole"
        Principal = {
          Service = "vpc-flow-logs.amazonaws.com"
        }
      }
    ]
  })
  tags = local.tags
}

resource "aws_iam_role_policy" "vpc_flow_logs" {
  name = "${local.name_prefix}-flow-logs-policy"
  role = aws_iam_role.vpc_flow_logs.id
  policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [
      {
        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogStreams"
        ]
        Effect   = "Allow"
        Resource = aws_cloudwatch_log_group.vpc_flow_logs.arn
      }
    ]
  })
}

#------------------------------------------------------------------------------
# Virtual Private Cloud (VPC)
#------------------------------------------------------------------------------
resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = merge(local.tags, {
    Name = "${local.name_prefix}-vpc"
  })
}

#------------------------------------------------------------------------------
# VPC Flow Logs
# CKV_AWS_12, CKV2_AWS_11, AVD-AWS-0102: VPC Flow Logs are enabled
#------------------------------------------------------------------------------
resource "aws_flow_log" "main" {
  log_destination      = aws_cloudwatch_log_group.vpc_flow_logs.arn
  log_destination_type = "cloud-watch-logs"
  iam_role_arn         = aws_iam_role.vpc_flow_logs.arn
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id
  tags                 = local.tags
}

#------------------------------------------------------------------------------
# Default Security Group Management
# CKV2_AWS_12, AVD-AWS-0101: Default Security Group should not allow traffic
#------------------------------------------------------------------------------
resource "aws_default_security_group" "main" {
  vpc_id = aws_vpc.main.id

  # Deny all ingress traffic by default
  ingress = []

  # Deny all egress traffic by default
  egress = []

  tags = merge(local.tags, {
    Name = "${local.name_prefix}-default-sg"
  })
}

#------------------------------------------------------------------------------
# Subnet
# CKV_AWS_88, AVD-AWS-0130: Subnet does not auto-assign public IPs
#------------------------------------------------------------------------------
resource "aws_subnet" "private" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.1.0/24"
  availability_zone = "${data.aws_region.current.name}a"

  map_public_ip_on_launch = false

  tags = merge(local.tags, {
    Name = "${local.name_prefix}-private-subnet"
  })
}

#------------------------------------------------------------------------------
# Network ACL
#------------------------------------------------------------------------------
resource "aws_network_acl" "main" {
  vpc_id     = aws_vpc.main.id
  subnet_ids = [aws_subnet.private.id]

  tags = merge(local.tags, {
    Name = "${local.name_prefix}-nacl"
  })
}

#------------------------------------------------------------------------------
# Network ACL Rules
# CKV_AWS_232, AVD-AWS-0105: Network ACL rules are not overly permissive.
# The default-deny posture is achieved by explicitly allowing specific traffic
# and relying on the implicit deny rule at the end.
#------------------------------------------------------------------------------

# Egress Rules: Allow outbound HTTP, HTTPS, and DNS. Deny everything else.
resource "aws_network_acl_rule" "egress_allow_http" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  egress         = true
  protocol       = "tcp" # 6
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 80
  to_port        = 80
}

resource "aws_network_acl_rule" "egress_allow_https" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 110
  egress         = true
  protocol       = "tcp" # 6
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 443
  to_port        = 443
}

resource "aws_network_acl_rule" "egress_allow_dns_udp" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 120
  egress         = true
  protocol       = "udp" # 17
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 53
  to_port        = 53
}

resource "aws_network_acl_rule" "egress_allow_dns_tcp" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 130
  egress         = true
  protocol       = "tcp" # 6
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 53
  to_port        = 53
}


# Ingress Rules: Allow return traffic on ephemeral ports. Deny everything else.
resource "aws_network_acl_rule" "ingress_allow_ephemeral_return" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  egress         = false
  protocol       = "tcp" # 6
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 1024
  to_port        = 65535
}

resource "aws_network_acl_rule" "ingress_allow_ephemeral_udp_return" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 110
  egress         = false
  protocol       = "udp" # 17
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 1024
  to_port        = 65535
}
