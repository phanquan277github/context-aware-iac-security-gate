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

#
# KMS Key for encrypting logs and other sensitive data
#
resource "aws_kms_key" "main" {
  description             = "KMS key for encrypting logs and other resources"
  deletion_window_in_days = 10
  enable_key_rotation     = true

  # Security Control: Enforce key policy with least privilege
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "Enable IAM User Permissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      },
    ]
  })

  tags = {
    Name        = "security-kms-key"
    Environment = "security-baseline"
  }
}

data "aws_caller_identity" "current" {}

#
# CloudWatch Log Group for VPC Flow Logs
#
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc/secure-flow-logs"
  retention_in_days = 90 # Security Control: Set a log retention policy
  kms_key_id        = aws_kms_key.main.arn

  tags = {
    Name        = "vpc-flow-logs-group"
    Environment = "security-baseline"
  }
}

#
# IAM Role for VPC Flow Logs to publish to CloudWatch
#
data "aws_iam_policy_document" "flow_logs_assume_role" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["vpc-flow-logs.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "flow_logs" {
  name               = "vpc-flow-logs-role"
  assume_role_policy = data.aws_iam_policy_document.flow_logs_assume_role.json
  tags = {
    Name        = "vpc-flow-logs-role"
    Environment = "security-baseline"
  }
}

data "aws_iam_policy_document" "flow_logs_policy" {
  # Security Control: Least-privilege IAM policy for Flow Logs
  statement {
    actions = [
      "logs:CreateLogGroup",
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogGroups",
      "logs:DescribeLogStreams"
    ]
    resources = ["${aws_cloudwatch_log_group.vpc_flow_logs.arn}:*"]
    effect    = "Allow"
  }
}

resource "aws_iam_role_policy" "flow_logs" {
  name   = "vpc-flow-logs-policy"
  role   = aws_iam_role.flow_logs.id
  policy = data.aws_iam_policy_document.flow_logs_policy.json
}

#
# Core VPC Resource
#
resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name        = "secure-vpc"
    Environment = "security-baseline"
  }
}

#
# VPC Flow Logging
#
resource "aws_flow_log" "main" {
  # Security Control: Enable VPC Flow Logs for traffic monitoring
  log_destination      = aws_cloudwatch_log_group.vpc_flow_logs.arn
  log_destination_type = "cloud-watch-logs"
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id
  iam_role_arn         = aws_iam_role.flow_logs.arn

  # Security Control: Use custom fields for more detailed logging
  log_format = "$${version} $${account-id} $${interface-id} $${srcaddr} $${dstaddr} $${srcport} $${dstport} $${protocol} $${packets} $${bytes} $${start} $${end} $${action} $${log-status} $${vpc-id} $${subnet-id} $${instance-id} $${tcp-flags} $${type} $${pkt-srcaddr} $${pkt-dstaddr} $${region} $${az-id} $${sublocation-type} $${sublocation-id} $${pkt-src-aws-service} $${pkt-dst-aws-service} $${flow-direction} $${traffic-path}"

  tags = {
    Name        = "secure-vpc-flow-log"
    Environment = "security-baseline"
  }

  depends_on = [aws_iam_role_policy.flow_logs]
}

#
# Private Subnet
#
resource "aws_subnet" "private_a" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.1.0/24"
  availability_zone = "us-east-1a"

  # Security Control: Disable public IP assignment by default
  map_public_ip_on_launch = false

  tags = {
    Name        = "private-subnet-a"
    Environment = "security-baseline"
  }
}

#
# Custom Network ACL with deny-by-default rules
#
resource "aws_network_acl" "secure" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name        = "secure-nacl"
    Environment = "security-baseline"
  }
}

# Security Control: Associate the secure NACL with the private subnet.
# This overrides the default NACL which allows all traffic.
resource "aws_network_acl_association" "private_a" {
  network_acl_id = aws_network_acl.secure.id
  subnet_id      = aws_subnet.private_a.id
}

#
# NACL Ingress Rules (Deny by default)
#

# Security Control: Allow inbound traffic for return connections (ephemeral ports)
resource "aws_network_acl_rule" "allow_inbound_ephemeral" {
  network_acl_id = aws_network_acl.secure.id
  rule_number    = 100
  egress         = false
  protocol       = "6" # TCP
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 1024
  to_port        = 65535
}

/*
# Example of a specific ingress rule. Uncomment and modify to allow traffic.
# Security Control: Least-privilege access, only allow specific trusted IPs.
resource "aws_network_acl_rule" "allow_inbound_ssh_from_corp" {
  network_acl_id = aws_network_acl.secure.id
  rule_number    = 200
  egress         = false
  protocol       = "6" # TCP
  rule_action    = "allow"
  cidr_block     = "203.0.113.0/24" # Replace with your trusted IP range
  from_port      = 22
  to_port        = 22
}
*/

# Security Control: Explicitly deny all other inbound traffic.
# AWS NACLs have an implicit deny, but an explicit deny is a clearer security posture.
resource "aws_network_acl_rule" "deny_all_inbound" {
  network_acl_id = aws_network_acl.secure.id
  rule_number    = 32766 # Second to last rule number
  egress         = false
  protocol       = "-1" # All protocols
  rule_action    = "deny"
  cidr_block     = "0.0.0.0/0"
  from_port      = 0
  to_port        = 0
}

#
# NACL Egress Rules (Deny by default)
#

# Security Control: Allow outbound HTTPS for updates, API calls, etc.
resource "aws_network_acl_rule" "allow_outbound_https" {
  network_acl_id = aws_network_acl.secure.id
  rule_number    = 100
  egress         = true
  protocol       = "6" # TCP
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 443
  to_port        = 443
}

# Security Control: Allow outbound HTTP for package managers, etc.
resource "aws_network_acl_rule" "allow_outbound_http" {
  network_acl_id = aws_network_acl.secure.id
  rule_number    = 110
  egress         = true
  protocol       = "6" # TCP
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 80
  to_port        = 80
}

# Security Control: Allow outbound DNS resolution
resource "aws_network_acl_rule" "allow_outbound_dns_udp" {
  network_acl_id = aws_network_acl.secure.id
  rule_number    = 120
  egress         = true
  protocol       = "17" # UDP
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 53
  to_port        = 53
}
resource "aws_network_acl_rule" "allow_outbound_dns_tcp" {
  network_acl_id = aws_network_acl.secure.id
  rule_number    = 121
  egress         = true
  protocol       = "6" # TCP
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 53
  to_port        = 53
}


# Security Control: Allow outbound traffic for return connections (ephemeral ports)
resource "aws_network_acl_rule" "allow_outbound_ephemeral" {
  network_acl_id = aws_network_acl.secure.id
  rule_number    = 130
  egress         = true
  protocol       = "6" # TCP
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 1024
  to_port        = 65535
}

# Security Control: Explicitly deny all other outbound traffic.
resource "aws_network_acl_rule" "deny_all_outbound" {
  network_acl_id = aws_network_acl.secure.id
  rule_number    = 32766 # Second to last rule number
  egress         = true
  protocol       = "-1" # All protocols
  rule_action    = "deny"
  cidr_block     = "0.0.0.0/0"
  from_port      = 0
  to_port        = 0
}
