terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = var.region
}

# --- Variables ---

variable "region" {
  description = "AWS region for the resources."
  type        = string
  default     = "us-east-1"
}

variable "bucket_name" {
  description = "The name of the S3 bucket to create."
  type        = string
  default     = "my-secure-app-bucket"
}

variable "logging_bucket_name" {
  description = "The name of the S3 bucket for storing access logs."
  type        = string
  default     = "my-secure-app-bucket-logs"
}

variable "denied_ip_address" {
  description = "The specific IP address (in CIDR notation) to deny access from."
  type        = string
  default     = "8.8.8.8/32" # Example IP
}

# --- KMS Key for S3 Encryption ---

resource "aws_kms_key" "s3_kms_key" {
  description             = "KMS key for encrypting S3 bucket objects"
  deletion_window_in_days = 10
  enable_key_rotation     = true
}

# --- S3 Bucket for Access Logs (Secure by default) ---

resource "aws_s3_bucket" "log_bucket" {
  # Bucket names must be globally unique
  bucket = "${var.logging_bucket_name}-${data.aws_caller_identity.current.account_id}"
}

resource "aws_s3_bucket_public_access_block" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id

  # Security Control: Block all public access for the logging bucket
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id

  # Security Control: Enforce server-side encryption with KMS for all objects
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_kms_key.arn
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_versioning" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id

  # Security Control: Enable versioning to prevent accidental data deletion
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id

  # Best Practice: Manage log file lifecycle to control costs
  rule {
    id     = "log-expiration"
    status = "Enabled"
    expiration {
      days = 90
    }
  }
}

# --- Main S3 Bucket with Security Controls ---

data "aws_caller_identity" "current" {}

resource "aws_s3_bucket" "main" {
  # Bucket names must be globally unique
  bucket = "${var.bucket_name}-${data.aws_caller_identity.current.account_id}"
}

resource "aws_s3_bucket_public_access_block" "main" {
  bucket = aws_s3_bucket.main.id

  # Security Control: Block all public access by default
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "main" {
  bucket = aws_s3_bucket.main.id

  # Security Control: Enforce server-side encryption at rest using KMS
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_kms_key.arn
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_logging" "main" {
  bucket = aws_s3_bucket.main.id

  # Security Control: Enable detailed server access logging
  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "s3-access-logs/${var.bucket_name}/"
}

resource "aws_s3_bucket_versioning" "main" {
  bucket = aws_s3_bucket.main.id

  # Security Control: Enable versioning to protect against accidental object deletion or overwrites
  versioning_configuration {
    status = "Enabled"
  }
}

# --- S3 Bucket Policy to Deny Access from a Specific IP ---

data "aws_iam_policy_document" "deny_ip_policy" {
  # Security Control: Explicitly deny access from a specific source IP address
  # This policy follows the principle of least privilege by adding a specific deny rule.
  statement {
    sid       = "DenyAccessFromSpecificIP"
    effect    = "Deny"
    principals {
      type        = "*"
      identifiers = ["*"]
    }
    actions   = ["s3:*"]
    resources = [
      aws_s3_bucket.main.arn,
      "${aws_s3_bucket.main.arn}/*",
    ]
    condition {
      test     = "IpAddress"
      variable = "aws:SourceIp"
      values   = [var.denied_ip_address]
    }
  }
}

resource "aws_s3_bucket_policy" "main" {
  bucket = aws_s3_bucket.main.id

  # The bucket policy is encoded using jsonencode as requested.
  policy = jsonencode({
    Version   = "2012-10-17"
    Id        = "DenySpecificIPPolicy"
    Statement = jsondecode(data.aws_iam_policy_document.deny_ip_policy.json).Statement
  })
}
