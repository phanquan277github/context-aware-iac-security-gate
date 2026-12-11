terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.5"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

locals {
  name_prefix = "secure-vpc-example"
  tags = {
    Terraform   = "true"
    Environment = "production"
    Project     = "SecureVPC"
  }
}

# Used for creating unique resource names
resource "random_string" "suffix" {
  length  = 8
  special = false
  upper   = false
}

# CKV_AWS_158: KMS CMK for CloudWatch Log Group Encryption
resource "aws_kms_key" "flow_logs_key" {
  description             = "KMS CMK for VPC Flow Logs encryption"
  deletion_window_in_days = 10
  enable_key_rotation     = true
  tags                    = local.tags
}

# CKV_AWS_158 & AVD-AWS-0017: Encrypted CloudWatch Log Group for VPC Flow Logs
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc-flow-logs/${local.name_prefix}-${random_string.suffix.result}"
  kms_key_id        = aws_kms_key.flow_logs_key.arn
  retention_in_days = 90
  tags              = local.tags
}

# IAM Role and Policy for VPC Flow Logs to write to CloudWatch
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
  name               = "${local.name_prefix}-flow-logs-role-${random_string.suffix.result}"
  assume_role_policy = data.aws_iam_policy_document.flow_logs_assume_role.json
  tags               = local.tags
}

# CKV_AWS_61, CKV_AWS_62, CKV_AWS_63: Least-privilege IAM policy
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

resource "aws_iam_policy" "flow_logs_policy" {
  name        = "${local.name_prefix}-flow-logs-policy-${random_string.suffix.result}"
  description = "Allows VPC Flow Logs to write to a specific CloudWatch Log Group"
  policy      = data.aws_iam_policy_document.flow_logs_policy.json
  tags        = local.tags
}

resource "aws_iam_role_policy_attachment" "flow_logs_attach" {
  role       = aws_iam_role.flow_logs_role.name
  policy_arn = aws_iam_policy.flow_logs_policy.arn
}

# AVD-AWS-0101: A new VPC, not the default one
resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(local.tags, {
    Name = "${local.name_prefix}-vpc-${random_string.suffix.result}"
  })
}

# CKV2_AWS_12 & AVD-AWS-0101: Manage the default security group to restrict all traffic
resource "aws_default_security_group" "main" {
  vpc_id = aws_vpc.main.id

  # Removing all default rules to enforce a deny-all posture
  ingress = []
  egress  = []

  tags = merge(local.tags, {
    Name = "${local.name_prefix}-default-sg-${random_string.suffix.result}"
  })
}

# CKV_AWS_12, CKV2_AWS_11, AVD-AWS-0102: VPC Flow Logs enabled for all traffic
resource "aws_flow_log" "main" {
  iam_role_arn         = aws_iam_role.flow_logs_role.arn
  log_destination_type = "cloud-watch-logs"
  log_group_name       = aws_cloudwatch_log_group.vpc_flow_logs.name
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id

  tags = merge(local.tags, {
    Name = "${local.name_prefix}-flow-logs-${random_string.suffix.result}"
  })
}

# CKV_AWS_88, AVD-AWS-0131: Subnet with public IP mapping disabled
resource "aws_subnet" "private" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = "us-east-1a"
  map_public_ip_on_launch = false

  tags = merge(local.tags, {
    Name = "${local.name_prefix}-private-subnet-${random_string.suffix.result}"
  })
}

# CKV_AWS_232, AVD-AWS-0105, AVD-AWS-0106, AVD-AWS-0108, AVD-AWS-0109:
# Network ACL with explicit, restrictive rules instead of allowing all traffic.
resource "aws_network_acl" "main" {
  vpc_id     = aws_vpc.main.id
  subnet_ids = [aws_subnet.private.id]

  # Egress rules: Allow standard outbound traffic (e.g., HTTP, HTTPS, DNS)
  egress {
    protocol   = "tcp"
    rule_no    = 100
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 443
    to_port    = 443
  }

  egress {
    protocol   = "tcp"
    rule_no    = 110
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 80
    to_port    = 80
  }

  # Ingress rules: Allow ephemeral responses for outbound traffic
  ingress {
    protocol   = "tcp"
    rule_no    = 100
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 1024
    to_port    = 65535
  }

  tags = merge(local.tags, {
    Name = "${local.name_prefix}-nacl-${random_string.suffix.result}"
  })
}
