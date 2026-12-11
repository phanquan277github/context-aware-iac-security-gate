terraform {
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

# KMS Key for encrypting CloudWatch Logs for VPC Flow Logging
resource "aws_kms_key" "vpc_flow_logs_key" {
  description             = "KMS key for encrypting VPC flow logs"
  deletion_window_in_days = 10
  enable_key_rotation     = true
  policy                  = data.aws_iam_policy_document.vpc_flow_logs_key_policy.json
  tags = {
    Name = "vpc-flow-logs-key"
  }
}

data "aws_iam_policy_document" "vpc_flow_logs_key_policy" {
  statement {
    sid    = "Enable IAM User Permissions"
    effect = "Allow"
    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"]
    }
    actions   = ["kms:*"]
    resources = ["*"]
  }

  statement {
    sid    = "Allow CloudWatch Logs to use the key"
    effect = "Allow"
    principals {
      type        = "Service"
      identifiers = ["logs.${provider.aws.region}.amazonaws.com"]
    }
    actions = [
      "kms:Encrypt*",
      "kms:Decrypt*",
      "kms:ReEncrypt*",
      "kms:GenerateDataKey*",
      "kms:Describe*"
    ]
    resources = ["*"] # Must be "*" for CloudWatch Logs to use it.
    condition {
      test     = "ArnEquals"
      variable = "kms:EncryptionContext:aws:logs:log-group-arn"
      values = [
        "arn:aws:logs:${provider.aws.region}:${data.aws_caller_identity.current.account_id}:log-group:${aws_cloudwatch_log_group.vpc_flow_logs.name}"
      ]
    }
  }
}

data "aws_caller_identity" "current" {}

# CloudWatch Log Group for VPC Flow Logs
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "secure-vpc-flow-logs"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.vpc_flow_logs_key.arn
  tags = {
    Name = "secure-vpc-flow-logs"
  }
}

# IAM Role and Policy for VPC Flow Logs
resource "aws_iam_role" "vpc_flow_logs_role" {
  name               = "vpc-flow-logs-role"
  description        = "IAM role for VPC Flow Logs to publish to CloudWatch"
  assume_role_policy = data.aws_iam_policy_document.vpc_flow_logs_assume_role.json
  tags = {
    Name = "vpc-flow-logs-role"
  }
}

data "aws_iam_policy_document" "vpc_flow_logs_assume_role" {
  statement {
    effect = "Allow"
    principals {
      type        = "Service"
      identifiers = ["vpc-flow-logs.amazonaws.com"]
    }
    actions = ["sts:AssumeRole"]
  }
}

resource "aws_iam_policy" "vpc_flow_logs_policy" {
  name        = "vpc-flow-logs-policy"
  description = "IAM policy for VPC Flow Logs to publish to CloudWatch"
  policy      = data.aws_iam_policy_document.vpc_flow_logs_policy.json
}

data "aws_iam_policy_document" "vpc_flow_logs_policy" {
  statement {
    effect = "Allow"
    actions = [
      "logs:CreateLogGroup",
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogGroups",
      "logs:DescribeLogStreams"
    ]
    resources = [aws_cloudwatch_log_group.vpc_flow_logs.arn]
  }
}

resource "aws_iam_role_policy_attachment" "vpc_flow_logs_attachment" {
  role       = aws_iam_role.vpc_flow_logs_role.name
  policy_arn = aws_iam_policy.vpc_flow_logs_policy.arn
}

# Secure VPC with Flow Logging enabled
resource "aws_vpc" "secure_vpc" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name = "secure-vpc"
  }
}

resource "aws_flow_log" "secure_vpc_flow_log" {
  iam_role_arn         = aws_iam_role.vpc_flow_logs_role.arn
  log_destination_type = "cloud-watch-logs"
  log_group_name       = aws_cloudwatch_log_group.vpc_flow_logs.name
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.secure_vpc.id
  tags = {
    Name = "secure-vpc-flow-log"
  }
}

# Secure Private Subnet
resource "aws_subnet" "secure_private_subnet" {
  vpc_id                  = aws_vpc.secure_vpc.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = "${provider.aws.region}a"
  map_public_ip_on_launch = false

  tags = {
    Name = "secure-private-subnet"
  }
}

# Secure Network ACL with least-privilege rules
resource "aws_network_acl" "secure_nacl" {
  vpc_id = aws_vpc.secure_vpc.id
  tags = {
    Name = "secure-nacl"
  }
}

resource "aws_network_acl_association" "secure_nacl_assoc" {
  network_acl_id = aws_network_acl.secure_nacl.id
  subnet_id      = aws_subnet.secure_private_subnet.id
}

# Egress rules: Allow outbound HTTP/HTTPS and DNS. Deny everything else by default.
resource "aws_network_acl_rule" "egress_allow_http" {
  network_acl_id = aws_network_acl.secure_nacl.id
  rule_number    = 100
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 80
  to_port        = 80
}

resource "aws_network_acl_rule" "egress_allow_https" {
  network_acl_id = aws_network_acl.secure_nacl.id
  rule_number    = 110
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 443
  to_port        = 443
}

resource "aws_network_acl_rule" "egress_allow_dns_udp" {
  network_acl_id = aws_network_acl.secure_nacl.id
  rule_number    = 120
  egress         = true
  protocol       = "udp"
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 53
  to_port        = 53
}

resource "aws_network_acl_rule" "egress_allow_dns_tcp" {
  network_acl_id = aws_network_acl.secure_nacl.id
  rule_number    = 130
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 53
  to_port        = 53
}

# Ingress rules: Allow return traffic from outbound requests. Deny sensitive ports explicitly. Deny everything else by default.
resource "aws_network_acl_rule" "ingress_allow_ephemeral_return" {
  network_acl_id = aws_network_acl.secure_nacl.id
  rule_number    = 100
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = "0.0.0.0/0"
  from_port      = 1024
  to_port        = 65535
}

resource "aws_network_acl_rule" "ingress_deny_ssh" {
  network_acl_id = aws_network_acl.secure_nacl.id
  rule_number    = 200
  egress         = false
  protocol       = "tcp"
  rule_action    = "deny"
  cidr_block     = "0.0.0.0/0"
  from_port      = 22
  to_port        = 22
}

resource "aws_network_acl_rule" "ingress_deny_rdp" {
  network_acl_id = aws_network_acl.secure_nacl.id
  rule_number    = 210
  egress         = false
  protocol       = "tcp"
  rule_action    = "deny"
  cidr_block     = "0.0.0.0/0"
  from_port      = 3389
  to_port        = 3389
}
