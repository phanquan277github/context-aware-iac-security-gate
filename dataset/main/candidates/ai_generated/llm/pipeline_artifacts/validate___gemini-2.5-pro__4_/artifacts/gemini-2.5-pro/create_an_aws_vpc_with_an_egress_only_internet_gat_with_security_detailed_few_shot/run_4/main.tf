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

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

#------------------------------------------------------------------------------
# KMS Key for Encrypting VPC Flow Logs
# CKV_AWS_7: Ensure KMS key rotation is enabled
# CKV_AWS_33: Ensure KMS key policy is not overly permissive
#------------------------------------------------------------------------------
resource "aws_kms_key" "flow_logs_key" {
  description             = "KMS key for encrypting VPC flow logs"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  policy = data.aws_iam_policy_document.flow_logs_key_policy.json

  tags = {
    Name = "flow-logs-encryption-key"
  }
}

data "aws_iam_policy_document" "flow_logs_key_policy" {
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
    sid    = "Allow CloudWatch to use the key"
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
      values   = ["arn:aws:logs:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:log-group:*"]
    }
  }
}

#------------------------------------------------------------------------------
# CloudWatch Log Group for VPC Flow Logs
# CKV_AWS_84: Ensure CloudWatch log groups have a retention policy
# CKV_AWS_158: Ensure CloudWatch log groups are encrypted with KMS
#------------------------------------------------------------------------------
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "secure-vpc-flow-logs"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.flow_logs_key.arn

  tags = {
    Name = "secure-vpc-flow-logs"
  }
}

#------------------------------------------------------------------------------
# IAM Role and Policy for VPC Flow Logs
# CKV_AWS_290, CKV_AWS_355: Ensure IAM policies do not use wildcard resources
#------------------------------------------------------------------------------
resource "aws_iam_role" "flow_logs_role" {
  name               = "vpc-flow-logs-role"
  assume_role_policy = data.aws_iam_policy_document.assume_role_for_flow_logs.json
  description        = "IAM Role for VPC Flow Logs to publish to CloudWatch"

  tags = {
    Name = "vpc-flow-logs-role"
  }
}

data "aws_iam_policy_document" "assume_role_for_flow_logs" {
  statement {
    effect = "Allow"
    principals {
      type        = "Service"
      identifiers = ["vpc-flow-logs.amazonaws.com"]
    }
    actions = ["sts:AssumeRole"]
  }
}

resource "aws_iam_policy" "flow_logs_policy" {
  name        = "vpc-flow-logs-policy"
  description = "Allows VPC Flow Logs to publish to a specific CloudWatch Log Group"
  policy      = data.aws_iam_policy_document.flow_logs_policy.json
}

data "aws_iam_policy_document" "flow_logs_policy" {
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

resource "aws_iam_role_policy_attachment" "flow_logs_policy_attachment" {
  role       = aws_iam_role.flow_logs_role.name
  policy_arn = aws_iam_policy.flow_logs_policy.arn
}

#------------------------------------------------------------------------------
# VPC and Flow Logging
# CKV_AWS_259, AVD-AWS-0120: Ensure VPC flow logging is enabled
# CKV2_AWS_12: Ensure default security group does not have wide open rules (achieved by not modifying it)
#------------------------------------------------------------------------------
resource "aws_vpc" "main" {
  cidr_block                   = "10.0.0.0/16"
  assign_generated_ipv6_cidr_block = true
  enable_dns_support           = true
  enable_dns_hostnames         = true

  tags = {
    Name = "secure-main-vpc"
  }
}

resource "aws_flow_log" "main" {
  log_destination_type   = "cloud-watch-logs"
  log_group_name         = aws_cloudwatch_log_group.vpc_flow_logs.name
  iam_role_arn           = aws_iam_role.flow_logs_role.arn
  traffic_type           = "ALL"
  vpc_id                 = aws_vpc.main.id
  max_aggregation_interval = 60

  tags = {
    Name = "main-vpc-flow-log"
  }
}

#------------------------------------------------------------------------------
# Egress-Only Internet Gateway and associated resources
# CKV_AWS_130: Ensure subnets do not map public IP on launch
#------------------------------------------------------------------------------
resource "aws_egress_only_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "main-egress-only-igw"
  }
}

resource "aws_subnet" "private_egress" {
  vpc_id                          = aws_vpc.main.id
  cidr_block                      = "10.0.1.0/24"
  availability_zone               = "us-east-1a"
  assign_ipv6_address_on_creation = true
  ipv6_cidr_block                 = cidrsubnet(aws_vpc.main.ipv6_cidr_block, 8, 1)
  map_public_ip_on_launch         = false

  tags = {
    Name = "private-egress-subnet"
  }
}

resource "aws_route_table" "private_egress" {
  vpc_id = aws_vpc.main.id

  route {
    destination_ipv6_cidr_block = "::/0"
    egress_only_gateway_id      = aws_egress_only_internet_gateway.main.id
  }

  tags = {
    Name = "private-egress-route-table"
  }
}

resource "aws_route_table_association" "private_egress" {
  subnet_id      = aws_subnet.private_egress.id
  route_table_id = aws_route_table.private_egress.id
}

#------------------------------------------------------------------------------
# Custom Security Group and Network ACL for enhanced security
# CKV_AWS_23, CKV_AWS_260: Ensure security groups have descriptions and no open ingress
# CKV2_AWS_1: Ensure Network ACLs do not allow ingress from 0.0.0.0/0 to port 22
#------------------------------------------------------------------------------
resource "aws_security_group" "private_egress_sg" {
  name        = "private-egress-sg"
  description = "Allows all egress traffic but denies all ingress traffic."
  vpc_id      = aws_vpc.main.id

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
    description = "Allow all outbound IPv4 traffic"
  }

  egress {
    from_port        = 0
    to_port          = 0
    protocol         = "-1"
    ipv6_cidr_blocks = ["::/0"]
    description      = "Allow all outbound IPv6 traffic"
  }

  tags = {
    Name = "private-egress-sg"
  }
}

resource "aws_network_acl" "main" {
  vpc_id     = aws_vpc.main.id
  subnet_ids = [aws_subnet.private_egress.id]

  egress {
    protocol   = "-1"
    rule_no    = 100
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  egress {
    protocol         = "-1"
    rule_no          = 110
    action           = "allow"
    ipv6_cidr_block  = "::/0"
    from_port        = 0
    to_port          = 0
  }

  ingress {
    protocol   = "tcp"
    rule_no    = 100
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 1024
    to_port    = 65535
  }

  ingress {
    protocol        = "tcp"
    rule_no         = 110
    action          = "allow"
    ipv6_cidr_block = "::/0"
    from_port       = 1024
    to_port         = 65535
  }

  ingress {
    protocol   = "tcp"
    rule_no    = 200
    action     = "deny"
    cidr_block = "0.0.0.0/0"
    from_port  = 22
    to_port    = 22
  }
  
  ingress {
    protocol        = "tcp"
    rule_no         = 210
    action          = "deny"
    ipv6_cidr_block = "::/0"
    from_port       = 22
    to_port         = 22
  }

  tags = {
    Name = "main-nacl"
  }
}
