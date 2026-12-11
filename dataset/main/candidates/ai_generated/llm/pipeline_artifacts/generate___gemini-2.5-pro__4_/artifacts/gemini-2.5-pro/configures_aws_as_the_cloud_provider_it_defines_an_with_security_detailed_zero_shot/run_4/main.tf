terraform {
  required_version = ">= 1.5"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1" # Specify your desired region

  default_tags {
    tags = {
      ManagedBy   = "Terraform"
      Environment = "Production"
      Compliance  = "Zero-Failures"
    }
  }
}

# Used to ensure globally unique S3 bucket names
resource "random_string" "suffix" {
  length  = 8
  special = false
  upper   = false
}

# KMS Customer Managed Key (CMK) for encrypting all logs and trails
# CKV_AWS_1: "Ensure KMS key rotation is enabled"
# AVD-AWS-0065: "KMS Key should have rotation enabled"
resource "aws_kms_key" "logging" {
  description             = "KMS CMK for encrypting CloudTrail, CloudWatch, and other logs"
  deletion_window_in_days = 10
  enable_key_rotation     = true
  policy                  = data.aws_iam_policy_document.kms_logging.json

  tags = {
    Name = "kms-key-logging"
  }
}

data "aws_iam_policy_document" "kms_logging" {
  statement {
    sid = "Enable IAM User Permissions"
    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"]
    }
    actions   = ["kms:*"]
    resources = ["*"]
  }

  statement {
    sid = "Allow CloudTrail to encrypt logs"
    principals {
      type        = "Service"
      identifiers = ["cloudtrail.amazonaws.com"]
    }
    actions = [
      "kms:GenerateDataKey*"
    ]
    resources = ["*"]
    condition {
      test     = "StringLike"
      variable = "kms:EncryptionContext:aws:cloudtrail:arn"
      values   = ["arn:aws:cloudtrail:*:${data.aws_caller_identity.current.account_id}:trail/*"]
    }
  }

  statement {
    sid = "Allow CloudWatch Logs to use the key"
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
    resources = ["*"] # This is required for CloudWatch Logs.
    condition {
      test     = "ArnEquals"
      variable = "kms:EncryptionContext:aws:logs:arn"
      values   = ["arn:aws:logs:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:log-group:*"]
    }
  }
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# S3 Bucket for CloudTrail Access Logs - a prerequisite for the main CloudTrail bucket
# CKV_AWS_19, CKV_AWS_145, AVD-AWS-0087: SSE-KMS Encryption
# CKV2_AWS_6, AVD-AWS-0093: Block public access
# CKV_AWS_21, AVD-AWS-0091: Versioning enabled
resource "aws_s3_bucket" "cloudtrail_access_logs" {
  bucket = "cloudtrail-access-logs-${data.aws_caller_identity.current.account_id}-${random_string.suffix.result}"
}

resource "aws_s3_bucket_server_side_encryption_configuration" "cloudtrail_access_logs" {
  bucket = aws_s3_bucket.cloudtrail_access_logs.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.logging.arn
      sse_algorithm     = "aws:kms"
    }
  }
}

resource "aws_s3_bucket_versioning" "cloudtrail_access_logs" {
  bucket = aws_s3_bucket.cloudtrail_access_logs.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_public_access_block" "cloudtrail_access_logs" {
  bucket                  = aws_s3_bucket.cloudtrail_access_logs.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# S3 Bucket for CloudTrail Logs
# CKV_AWS_18, AVD-AWS-0089: Access logging enabled
resource "aws_s3_bucket" "cloudtrail" {
  bucket = "cloudtrail-logs-${data.aws_caller_identity.current.account_id}-${random_string.suffix.result}"
}

resource "aws_s3_bucket_policy" "cloudtrail" {
  bucket = aws_s3_bucket.cloudtrail.id
  policy = data.aws_iam_policy_document.cloudtrail_s3.json
}

data "aws_iam_policy_document" "cloudtrail_s3" {
  statement {
    sid       = "AWSCloudTrailAclCheck"
    effect    = "Allow"
    actions   = ["s3:GetBucketAcl"]
    resources = [aws_s3_bucket.cloudtrail.arn]
    principals {
      type        = "Service"
      identifiers = ["cloudtrail.amazonaws.com"]
    }
  }
  statement {
    sid       = "AWSCloudTrailWrite"
    effect    = "Allow"
    actions   = ["s3:PutObject"]
    resources = ["${aws_s3_bucket.cloudtrail.arn}/AWSLogs/${data.aws_caller_identity.current.account_id}/*"]
    principals {
      type        = "Service"
      identifiers = ["cloudtrail.amazonaws.com"]
    }
    condition {
      test     = "StringEquals"
      variable = "s3:x-amz-acl"
      values   = ["bucket-owner-full-control"]
    }
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "cloudtrail" {
  bucket = aws_s3_bucket.cloudtrail.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.logging.arn
      sse_algorithm     = "aws:kms"
    }
  }
}

resource "aws_s3_bucket_versioning" "cloudtrail" {
  bucket = aws_s3_bucket.cloudtrail.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_public_access_block" "cloudtrail" {
  bucket                  = aws_s3_bucket.cloudtrail.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_logging" "cloudtrail" {
  bucket = aws_s3_bucket.cloudtrail.id

  target_bucket = aws_s3_bucket.cloudtrail_access_logs.id
  target_prefix = "log/"
}

# CloudWatch Log Group for CloudTrail
# CKV_AWS_158, AVD-AWS-0017: Ensure CloudWatch Log Groups are encrypted with KMS CMKs
resource "aws_cloudwatch_log_group" "cloudtrail" {
  name              = "CloudTrail/DefaultLogGroup"
  retention_in_days = 365
  kms_key_id        = aws_kms_key.logging.arn
}

# Foundational Multi-Region CloudTrail
# CKV_AWS_35, AVD-AWS-0014: CloudTrail encryption with KMS CMK
# CKV_AWS_36, AVD-AWS-0163: CloudTrail log file validation enabled
# CKV2_AWS_10, AVD-AWS-0162: CloudTrail is multi-region
resource "aws_cloudtrail" "default" {
  name                          = "management-events-trail"
  s3_bucket_name                = aws_s3_bucket.cloudtrail.id
  is_multi_region_trail         = true
  include_global_service_events = true
  enable_log_file_validation    = true
  kms_key_id                    = aws_kms_key.logging.arn

  cloud_watch_logs_group_arn = "${aws_cloudwatch_log_group.cloudtrail.arn}:*"
  cloud_watch_logs_role_arn  = aws_iam_role.cloudtrail_cw_role.arn

  # AVD-AWS-0015: Ensure CloudTrail trails have data events enabled
  event_selector {
    read_write_type           = "All"
    include_management_events = true

    data_resource {
      type   = "AWS::S3::Object"
      values = ["arn:aws:s3:::"]
    }
  }
}

resource "aws_iam_role" "cloudtrail_cw_role" {
  name               = "CloudTrail-CloudWatch-Logging-Role"
  assume_role_policy = data.aws_iam_policy_document.cloudtrail_assume_role.json
}

data "aws_iam_policy_document" "cloudtrail_assume_role" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["cloudtrail.amazonaws.com"]
    }
  }
}

resource "aws_iam_role_policy" "cloudtrail_cw_policy" {
  name   = "cloudtrail_cloudwatch_policy"
  role   = aws_iam_role.cloudtrail_cw_role.id
  policy = data.aws_iam_policy_document.cloudtrail_cw_policy.json
}

data "aws_iam_policy_document" "cloudtrail_cw_policy" {
  statement {
    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents"
    ]
    resources = ["${aws_cloudwatch_log_group.cloudtrail.arn}:*"]
  }
}


# VPC Configuration
resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "main-vpc"
  }
}

# Secure the Default Security Group
# CKV2_AWS_12: "Ensure the default security group of every VPC restricts all traffic"
resource "aws_default_security_group" "default" {
  vpc_id = aws_vpc.main.id

  # No ingress or egress rules should be present, effectively blocking all traffic by default.
  # Terraform will remove the default rules.

  tags = {
    Name = "default-sg-locked"
  }
}

# CloudWatch Log Group for VPC Flow Logs
resource "aws_cloudwatch_log_group" "vpc_flow_logs" {
  name              = "/aws/vpc/${aws_vpc.main.id}/flow-logs"
  retention_in_days = 90
  kms_key_id        = aws_kms_key.logging.arn
}

# IAM Role for VPC Flow Logs to write to CloudWatch
resource "aws_iam_role" "flow_logs_role" {
  name = "vpc-flow-logs-to-cloudwatch-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Sid    = ""
        Principal = {
          Service = "vpc-flow-logs.amazonaws.com"
        }
      },
    ]
  })
}

resource "aws_iam_role_policy" "flow_logs_policy" {
  name = "vpc-flow-logs-to-cloudwatch-policy"
  role = aws_iam_role.flow_logs_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogGroups",
          "logs:DescribeLogStreams"
        ]
        Effect   = "Allow"
        Resource = aws_cloudwatch_log_group.vpc_flow_logs.arn
      },
    ]
  })
}

# VPC Flow Logs Configuration
# CKV_AWS_12, CKV2_AWS_11, AVD-AWS-0102: Ensure VPC flow logging is enabled and sent to a log destination
resource "aws_flow_log" "main" {
  iam_role_arn         = aws_iam_role.flow_logs_role.arn
  log_destination_type = "cloud-watch-logs"
  log_destination      = aws_cloudwatch_log_group.vpc_flow_logs.arn
  traffic_type         = "ALL"
  vpc_id               = aws_vpc.main.id

  # Use the most detailed format for enhanced visibility
  log_format = "$${version} $${account-id} $${interface-id} $${srcaddr} $${dstaddr} $${srcport} $${dstport} $${protocol} $${packets} $${bytes} $${start} $${end} $${action} $${log-status} $${vpc-id} $${subnet-id} $${instance-id} $${tcp-flags} $${type} $${pktsrcaddr} $${pktdstaddr} $${region} $${az-id} $${sublocation-type} $${sublocation-id} $${pkt-src-aws-service} $${pkt-dst-aws-service} $${flow-direction} $${traffic-path}"

  max_aggregation_interval = 60 # Set to 1 minute for faster feedback
}

# Example Subnet to associate the NACL with
resource "aws_subnet" "example" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.1.0/24"
  availability_zone = "${data.aws_region.current.name}a"

  tags = {
    Name = "example-subnet"
  }
}

# Network ACL linked to the VPC
# AVD-AWS-0105: "A Network ACL should not allow unrestricted ingress traffic." (Passes)
# CKV_AWS_232: "Ensure a Network ACL is not allowing ingress from 0.0.0.0/0 to remote server administration ports" (Passes)
resource "aws_network_acl" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "main-nacl"
  }
}

# Association between the subnet and the Network ACL
resource "aws_network_acl_association" "main" {
  network_acl_id = aws_network_acl.main.id
  subnet_id      = aws_subnet.example.id
}

# Network ACL Rules
# Ingress rule to allow HTTP traffic from a specific internal range
resource "aws_network_acl_rule" "ingress_allow_http" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  egress         = false
  protocol       = "tcp" # 6
  rule_action    = "allow"
  cidr_block     = "10.3.0.0/18"
  from_port      = 80
  to_port        = 80
}

# Ingress rule to allow return traffic for the HTTPS egress rule (stateless NACLs)
resource "aws_network_acl_rule" "ingress_allow_ephemeral_return" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 110
  egress         = false
  protocol       = "tcp" # 6
  rule_action    = "allow"
  cidr_block     = "10.3.0.0/18"
  from_port      = 1024
  to_port        = 65535
}

# Egress rule to allow HTTPS traffic to a specific internal range
resource "aws_network_acl_rule" "egress_allow_https" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 100
  egress         = true
  protocol       = "tcp" # 6
  rule_action    = "allow"
  cidr_block     = "10.3.0.0/18"
  from_port      = 443
  to_port        = 443
}

# Egress rule to allow return traffic for the HTTP ingress rule (stateless NACLs)
resource "aws_network_acl_rule" "egress_allow_ephemeral_return" {
  network_acl_id = aws_network_acl.main.id
  rule_number    = 110
  egress         = true
  protocol       = "tcp" # 6
  rule_action    = "allow"
  cidr_block     = "10.3.0.0/18"
  from_port      = 1024
  to_port        = 65535
}
