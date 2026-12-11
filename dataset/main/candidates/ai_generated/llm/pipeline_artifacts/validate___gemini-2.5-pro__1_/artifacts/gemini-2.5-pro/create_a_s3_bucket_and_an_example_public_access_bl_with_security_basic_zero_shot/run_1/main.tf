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
  region = "us-east-1"
}

data "aws_caller_identity" "current" {}

locals {
  # Use a consistent naming prefix for all resources
  name_prefix = "example-secure"
  common_tags = {
    Environment = "Example"
    ManagedBy   = "Terraform"
    Project     = "SecureS3Bucket"
  }
}

# KMS Customer-Managed Key for S3 bucket encryption
# Using a CMK provides more granular control and auditability over data encryption.
resource "aws_kms_key" "s3_key" {
  description             = "KMS key for encrypting the primary S3 bucket"
  deletion_window_in_days = 7
  enable_key_rotation     = true

  tags = local.common_tags
}

# S3 bucket for storing access logs
# It's a best practice to store logs in a separate, dedicated bucket.
resource "aws_s3_bucket" "access_logs" {
  bucket_prefix = "${local.name_prefix}-access-logs-"

  tags = local.common_tags
}

# Enforce server-side encryption (SSE-S3) for the access logs bucket.
resource "aws_s3_bucket_server_side_encryption_configuration" "access_logs" {
  bucket = aws_s3_bucket.access_logs.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Prevent public access to the access logs bucket.
resource "aws_s3_bucket_public_access_block" "access_logs" {
  bucket = aws_s3_bucket.access_logs.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enable versioning on the access logs bucket to prevent accidental deletion or modification of logs.
resource "aws_s3_bucket_versioning" "access_logs" {
  bucket = aws_s3_bucket.access_logs.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Apply a bucket policy to the logs bucket to allow the S3 logging service to write objects.
resource "aws_s3_bucket_policy" "access_logs" {
  bucket = aws_s3_bucket.access_logs.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowS3LoggingService"
        Effect    = "Allow"
        Principal = { Service = "logging.s3.amazonaws.com" }
        Action    = "s3:PutObject"
        Resource  = "${aws_s3_bucket.access_logs.arn}/*"
        Condition = {
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
          ArnLike = {
            "aws:SourceArn" = "arn:aws:s3:::${aws_s3_bucket.main.id}"
          }
        }
      },
    ]
  })
}

# The primary S3 bucket
resource "aws_s3_bucket" "main" {
  bucket_prefix = "${local.name_prefix}-data-"

  tags = local.common_tags
}

# Block all public access to the S3 bucket.
# This is a critical security control to prevent accidental data exposure.
resource "aws_s3_bucket_public_access_block" "main" {
  bucket = aws_s3_bucket.main.id

  # Block new public ACLs and uploading public objects
  block_public_acls = true
  # Block new public bucket policies
  block_public_policy = true
  # Ignore public ACLs on this bucket and any objects it contains
  ignore_public_acls = true
  # Restrict access to this bucket to only AWS services and authorized users within the account
  restrict_public_buckets = true
}

# Enable versioning to protect against accidental object deletion or overwrites.
resource "aws_s3_bucket_versioning" "main" {
  bucket = aws_s3_bucket.main.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Enable server-side encryption using the customer-managed KMS key.
resource "aws_s3_bucket_server_side_encryption_configuration" "main" {
  bucket = aws_s3_bucket.main.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true # S3 Bucket Key reduces KMS requests cost
  }
}

# Enable access logging to track all requests made to the bucket.
resource "aws_s3_bucket_logging" "main" {
  bucket = aws_s3_bucket.main.id

  target_bucket = aws_s3_bucket.access_logs.id
  target_prefix = "logs/"
}

# Configure lifecycle rules for backup, retention, and cost optimization.
resource "aws_s3_bucket_lifecycle_configuration" "main" {
  bucket = aws_s3_bucket.main.id

  rule {
    id     = "ExpireOldVersionsAndCleanIncompleteUploads"
    status = "Enabled"

    # Clean up noncurrent (old) versions of objects after 90 days.
    noncurrent_version_expiration {
      noncurrent_days = 90
    }

    # Abort and clean up incomplete multipart uploads after 7 days.
    # This is a security and cost-saving measure.
    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}
