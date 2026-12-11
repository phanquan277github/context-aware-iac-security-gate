terraform {
  required_version = ">= 1.3.0"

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
# VPC and Core Networking
#------------------------------------------------------------------------------

resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name        = "secure-main-vpc"
    Environment = "production"
  }
}

resource "aws_subnet" "private_app_1" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.1.0/24"
  availability_zone = "us-east-1a" # Specify your desired AZ

  # Security: Explicitly disable public IP assignment on launch for this private subnet
  map_public_ip_on_launch = false

  tags = {
    Name        = "private-app-subnet-1"
    Environment = "production"
    Tier        = "Private"
  }
}

#------------------------------------------------------------------------------
# Network Access Control
#------------------------------------------------------------------------------

resource "aws_network_acl" "private_app_nacl" {
  vpc_id = aws_vpc.main.id

  # Security: By default, NACLs deny all traffic. Rules below explicitly allow required traffic.
  # This default-deny stance is a core security principle.

  tags = {
    Name        = "private-app-nacl"
    Environment = "production"
  }
}

resource "aws_network_acl_association" "private_app_1" {
  network_acl_id = aws_network_acl.private_app_nacl.id
  subnet_id      = aws_subnet.private_app_1.id
}

#---------------------------------------
# Ingress (Inbound) Rules
#---------------------------------------

resource "aws_network_acl_rule" "allow_inbound_ephemeral_return" {
  network_acl_id = aws_network_acl.private_app_nacl.id
  rule_number    = 100
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = aws_vpc.main.cidr_block # Security: Restrict to internal VPC traffic
  from_port      = 1024
  to_port        = 65535

  # Security Comment: Allows return traffic from outbound requests initiated within the VPC.
}

resource "aws_network_acl_rule" "allow_inbound_https_internal" {
  network_acl_id = aws_network_acl.private_app_nacl.id
  rule_number    = 110
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = aws_vpc.main.cidr_block # Security: Only allow internal VPC traffic for HTTPS
  from_port      = 443
  to_port        = 443
}

resource "aws_network_acl_rule" "allow_inbound_ssh_bastion" {
  network_acl_id = aws_network_acl.private_app_nacl.id
  rule_number    = 120
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "10.0.100.0/24" # Security: Example CIDR for a specific bastion/management subnet
  from_port      = 22
  to_port        = 22
}


#---------------------------------------
# Egress (Outbound) Rules
#---------------------------------------

resource "aws_network_acl_rule" "allow_outbound_https" {
  network_acl_id = aws_network_acl.private_app_nacl.id
  rule_number    = 100
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0" # Security: Allows access to external services (e.g., AWS APIs, package repos) via NAT Gateway
  from_port      = 443
  to_port        = 443
}

resource "aws_network_acl_rule" "allow_outbound_dns_udp" {
  network_acl_id = aws_network_acl.private_app_nacl.id
  rule_number    = 110
  egress         = true
  protocol       = "udp"
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 53
  to_port        = 53

  # Security Comment: Allows DNS resolution, necessary for most outbound connections.
}

resource "aws_network_acl_rule" "allow_outbound_dns_tcp" {
  network_acl_id = aws_network_acl.private_app_nacl.id
  rule_number    = 111
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 53
  to_port        = 53
}


#------------------------------------------------------------------------------
# Logging and Monitoring - VPC Flow Logs
#------------------------------------------------------------------------------

# Security: A customer-managed KMS key to encrypt CloudWatch logs
resource "aws_kms_key" "flow_logs_key" {
  description             = "KMS key for encrypting VPC flow logs in CloudWatch"
  deletion_window_in_days = 7
  enable_key_rotation     = true

  tags = {
    Name = "flow-logs-kms-key"
  }
}

# Security: KMS Key policy to allow the CloudWatch Logs service to use the key
data "aws_iam_policy_document" "flow_logs_key_policy" {
  statement {
    sid    = "Enable CloudWatch Logs to use the key"
    effect = "Allow"
    principals {
      type        = "Service"
      identifiers = ["logs.${data.aws_region.current.name}.amazonaws.com"]
    }
    actions = [
      "kms:Encrypt*",
      "kms:Decrypt*",
      "kms:ReEncrypt*",
      "kms:GenerateDataKey*",
      "kms:Describe*"
    ]
    resources = ["*"]
    condition {
      test     = "ArnEquals"
      variable = "kms:EncryptionContext:aws:logs:arn"
      values   = ["arn:${data.aws_partition.current.partition}:logs:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:log-group:*"]
    }
  }
}

resource "aws_kms_key_policy" "flow_logs_key" {
  key_id     = aws_kms_key.flow_logs_key.id
  policy     = data.aws_iam_policy_document.flow_logs_key_policy.json
}

# Security: Log group for storing VPC Flow Logs, encrypted with our KMS key
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc/secure-vpc-flow-logs"
  retention_in_days = 30 # Security: Set a reasonable log retention period
  kms_key_id        = aws_kms_key.flow_logs_key.arn

  tags = {
    Name = "vpc-flow-logs-group"
  }
}

# Security: IAM Role for the VPC Flow Logs service to publish to CloudWatch
resource "aws_iam_role" "flow_logs_role" {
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
}

resource "aws_iam_role_policy" "flow_logs_policy" {
  name = "vpc-flow-logs-policy"
  role = aws_iam_role.flow_logs_role.id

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

# Security: Enable VPC Flow Logs for all traffic (accepted and rejected)
resource "aws_flow_log" "main_vpc_flow_logs" {
  iam_role_arn    = aws_iam_role.flow_logs_role.arn
  log_destination = aws_cloudwatch_log_group.vpc_flow_logs.arn
  traffic_type    = "ALL"
  vpc_id          = aws_vpc.main.id

  # Security: Use a detailed log format for better analysis
  log_format = "$${version} $${account-id} $${interface-id} $${srcaddr} $${dstaddr} $${srcport} $${dstport} $${protocol} $${packets} $${bytes} $${start} $${end} $${action} $${log-status} $${vpc-id} $${subnet-id} $${instance-id} $${tcp-flags} $${type} $${pkt-srcaddr} $${pkt-dstaddr} $${region} $${az-id} $${sublocation-type} $${sublocation-id} $${pkt-src-aws-service} $${pkt-dst-aws-service} $${flow-direction} $${traffic-path}"

  depends_on = [aws_iam_role_policy.flow_logs_policy]
}

#------------------------------------------------------------------------------
# Data Sources
#------------------------------------------------------------------------------

data "aws_region" "current" {}
data "aws_partition" "current" {}
data "aws_caller_identity" "current" {}
