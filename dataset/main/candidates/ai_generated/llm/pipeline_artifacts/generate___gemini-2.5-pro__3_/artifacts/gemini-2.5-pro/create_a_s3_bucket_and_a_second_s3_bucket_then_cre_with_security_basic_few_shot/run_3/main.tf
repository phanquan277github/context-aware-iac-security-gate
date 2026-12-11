terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

variable "aws_region" {
  description = "The AWS region to deploy resources in."
  type        = string
  default     = "us-east-1"
}

variable "primary_bucket_name" {
  description = "The name for the primary S3 bucket."
  type        = string
}

variable "logging_bucket_name" {
  description = "The name for the S3 bucket to store access logs."
  type        = string
}

variable "common_tags" {
  description = "A map of tags to assign to all resources."
  type        = map(string)
  default = {
    Terraform   = "true"
    Environment = "production"
  }
}

# --- KMS Key for S3 Encryption ---

resource "aws_kms_key" "s3_key" {
  description             = "KMS key for encrypting S3 buckets"
  deletion_window_in_days = 10
  enable_key_rotation     = true # Security Best Practice: Enable key rotation
  tags                    = var.common_tags
}

resource "aws_kms_alias" "s3_key" {
  name          = "alias/s3-secure-key"
  target_key_id = aws_kms_key.s3_key.key_id
}

# --- Primary S3 Bucket ---

resource "aws_s3_bucket" "primary" {
  bucket = var.primary_bucket_name
  tags   = var.common_tags
}

# Security Control: Block all public access configurations for the primary bucket
resource "aws_s3_bucket_public_access_block" "primary" {
  bucket = aws_s3_bucket.primary.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enforce server-side encryption at rest using a customer-managed KMS key
resource "aws_s3_bucket_server_side_encryption_configuration" "primary" {
  bucket = aws_s3_bucket.primary.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    bucket_key_enabled = true # Reduces KMS API calls and cost
  }
}

# Security Control: Enable versioning for data protection (recover from accidental deletion/overwrite)
resource "aws_s3_bucket_versioning" "primary" {
  bucket = aws_s3_bucket.primary.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security Control: Enforce encryption in transit by denying any non-HTTPS requests
resource "aws_s3_bucket_policy" "primary_enforce_tls" {
  bucket = aws_s3_bucket.primary.id
  policy = data.aws_iam_policy_document.primary_enforce_tls.json
}

data "aws_iam_policy_document" "primary_enforce_tls" {
  statement {
    sid       = "EnforceTLSRequests"
    effect    = "Deny"
    principals {
      type        = "*"
      identifiers = ["*"]
    }
    actions   = ["s3:*"]
    resources = [
      aws_s3_bucket.primary.arn,
      "${aws_s3_bucket.primary.arn}/*",
    ]
    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

# --- Logging S3 Bucket ---

resource "aws_s3_bucket" "logging" {
  bucket = var.logging_bucket_name
  tags   = var.common_tags
}

# Security Control: Block all public access configurations for the logging bucket
resource "aws_s3_bucket_public_access_block" "logging" {
  bucket = aws_s3_bucket.logging.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enforce server-side encryption at rest using a customer-managed KMS key
resource "aws_s3_bucket_server_side_encryption_configuration" "logging" {
  bucket = aws_s3_bucket.logging.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    bucket_key_enabled = true
  }
}

# Security Control: Enable versioning for log file integrity
resource "aws_s3_bucket_versioning" "logging" {
  bucket = aws_s3_bucket.logging.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security Control: Set a lifecycle policy to manage log retention and reduce costs
resource "aws_s3_bucket_lifecycle_configuration" "logging" {
  bucket = aws_s3_bucket.logging.id

  rule {
    id     = "log-retention"
    status = "Enabled"

    expiration {
      days = 90
    }

    noncurrent_version_expiration {
      noncurrent_days = 30
    }

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}

# Security Control: Apply a least-privilege policy to allow the S3 logging service to write objects
resource "aws_s3_bucket_policy" "logging" {
  bucket = aws_s3_bucket.logging.id
  policy = data.aws_iam_policy_document.logging.json
}

data "aws_iam_policy_document" "logging" {
  statement {
    sid    = "S3ServerAccessLogsPolicy"
    effect = "Allow"
    principals {
      type        = "Service"
      identifiers = ["logging.s3.amazonaws.com"]
    }
    actions   = ["s3:PutObject"]
    resources = ["${aws_s3_bucket.logging.arn}/log/*"]

    # Condition to ensure the logs are from the correct source account
    condition {
      test     = "ArnLike"
      variable = "aws:SourceArn"
      values   = [aws_s3_bucket.primary.arn]
    }
  }
}

# --- Logging Configuration for Primary Bucket ---

# Security Control: Enable server access logging for the primary bucket
resource "aws_s3_bucket_logging" "primary" {
  bucket = aws_s3_bucket.primary.id

  target_bucket = aws_s3_bucket.logging.id
  target_prefix = "log/" # User-specified log object key prefix
}
