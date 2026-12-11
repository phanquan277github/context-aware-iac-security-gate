terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

# KMS Customer Managed Key (CMK) for encrypting logs
resource "aws_kms_key" "flow_logs_key" {
  description             = "KMS CMK for encrypting VPC Flow Logs in CloudWatch"
  enable_key_rotation     = true
  deletion_window_in_days = 7

  tags = {
    Name = "flow-logs-encryption-key"
  }
}

# CloudWatch Log Group for VPC Flow Logs
# CKV_AWS_158, AVD-AWS-0017: Ensure CloudWatch log groups are encrypted
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "secure-vpc-flow-logs"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.flow_logs_key.arn

  tags = {
    Name = "secure-vpc-flow-logs"
  }
}

# IAM Role and Policy for VPC Flow Logs service
data "aws_iam_policy_document" "flow_logs_assume_role" {
  statement {
    principals {
      type        = "Service"
      identifiers = ["vpc-flow-logs.amazonaws.com"]
    }
    actions = ["sts:AssumeRole"]
  }
}

resource "aws_iam_role" "flow_logs_role" {
  name               = "vpc-flow-logs-iam-role"
  description        = "IAM role for VPC Flow Logs to publish to CloudWatch Logs"
  assume_role_policy = data.aws_iam_policy_document.flow_logs_assume_role.json
}

data "aws_iam_policy_document" "flow_logs_policy" {
  statement {
    effect = "Allow"
    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogStreams"
    ]
    resources = [aws_cloudwatch_log_group.vpc_flow_logs.arn]
  }
}

resource "aws_iam_role_policy" "flow_logs_policy" {
  name   = "vpc-flow-logs-policy"
  role   = aws_iam_role.flow_logs_role.id
  policy = data.aws_iam_policy_document.flow_logs_policy.json
}

# Secure VPC
resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "secure-main-vpc"
  }
}

# CKV2_AWS_12, AVD-AWS-0101, AVD-AWS-0106: Restrict all traffic on the default security group
resource "aws_default_security_group" "main" {
  vpc_id = aws_vpc.main.id

  # No ingress rules
  ingress = []

  # No egress rules
  egress = []

  tags = {
    Name = "secure-main-vpc-default-sg"
  }
}

# CKV_AWS_12, CKV2_AWS_11, AVD-AWS-0102: Enable VPC Flow Logs for all traffic
resource "aws_flow_log" "main" {
  iam_role_arn         = aws_iam_role.flow_logs_role.arn
  log_destination      = aws_cloudwatch_log_group.vpc_flow_logs.arn
  log_destination_type = "cloud-watch-logs"
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id
  log_format = "$${version} $${account-id} $${interface-id} $${srcaddr} $${dstaddr} $${srcport} $${dstport} $${protocol} $${packets} $${bytes} $${start} $${end} $${action} $${log-status}"

  destination_options {
    file_format                = "plain-text"
    per_hour_partition         = true
    hive_compatible_partitions = false
  }

  tags = {
    Name = "secure-vpc-flow-logs"
  }
}

# Secure Network ACL to be associated with subnets
resource "aws_network_acl" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "secure-main-nacl"
  }
}

# CKV_AWS_232, AVD-AWS-0105: NACLs should not allow unrestricted access to admin ports
resource "aws_network_acl_rule" "ingress_allow_ephemeral_return" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  egress         = false
  protocol       = "6" # TCP
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 1024
  to_port        = 65535
}

resource "aws_network_acl_rule" "ingress_deny_all" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 32767
  egress         = false
  protocol       = "-1" # all
  rule_action    = "deny"
  cidr_block     = "0.0.0.0/0"
  from_port      = 0
  to_port        = 0
}

resource "aws_network_acl_rule" "egress_allow_http" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  egress         = true
  protocol       = "6" # TCP
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 80
  to_port        = 80
}

resource "aws_network_acl_rule" "egress_allow_https" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 110
  egress         = true
  protocol       = "6" # TCP
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 443
  to_port        = 443
}

resource "aws_network_acl_rule" "egress_deny_all" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 32767
  egress         = true
  protocol       = "-1" # all
  rule_action    = "deny"
  cidr_block     = "0.0.0.0/0"
  from_port      = 0
  to_port        = 0
}

# Private Subnet
# CKV_AWS_88, AVD-AWS-0131: Ensure EC2 instances do not have a public IP address
resource "aws_subnet" "private" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = "us-east-1a"
  map_public_ip_on_launch = false

  tags = {
    Name = "secure-private-subnet-a"
  }
}

# Associate the secure NACL with the private subnet
resource "aws_network_acl_association" "private" {
  network_acl_id = aws_network_acl.main.id
  subnet_id      = aws_subnet.private.id
}
