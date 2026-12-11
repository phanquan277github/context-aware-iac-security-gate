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

locals {
  # Define common tags for all resources to ensure consistent metadata and cost tracking.
  common_tags = {
    Terraform   = "true"
    Environment = "example"
    Project     = "s3-logging-setup"
  }
}

# --- KMS Key for S3 Encryption ---
# A customer-managed KMS key is created to provide an extra layer of security and control over S3 bucket encryption.
resource "aws_kms_key" "s3_key" {
  description             = "KMS key for encrypting S3 buckets"
  deletion_window_in_days = 7
  enable_key_rotation     = true

  tags = local.common_tags
}

# --- S3 Bucket for Logs (Target) ---
# This bucket is specifically configured to receive access logs.
resource "aws_s3_bucket" "log_bucket" {
  bucket = "example-s3-access-logs-target-bucket" # Bucket names must be globally unique

  tags = local.common_tags
}

# Security: Set the bucket ACL to grant the S3 logging service principal write permissions.
resource "aws_s3_bucket_acl" "log_bucket_acl" {
  bucket = aws_s3_bucket.log_bucket.id
  acl    = "log-delivery-write"
}

# Security: Enable server-side encryption using the customer-managed KMS key.
resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket_sse" {
  bucket = aws_s3_bucket.log_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

# Security & Governance: Enable versioning to preserve, retrieve, and restore every version of every object.
resource "aws_s3_bucket_versioning" "log_bucket_versioning" {
  bucket = aws_s3_bucket.log_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security: Block all public access to the log bucket.
resource "aws_s3_bucket_public_access_block" "log_bucket_pab" {
  bucket = aws_s3_bucket.log_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Governance: Configure a lifecycle rule to automatically expire old logs after 90 days.
resource "aws_s3_bucket_lifecycle_configuration" "log_bucket_lifecycle" {
  bucket = aws_s3_bucket.log_bucket.id

  rule {
    id     = "expire-logs"
    status = "Enabled"

    expiration {
      days = 90
    }
  }
}

# --- S3 Bucket for Data (Source) ---
# This is the primary bucket whose access will be logged.
resource "aws_s3_bucket" "data_bucket" {
  bucket = "example-s3-data-source-bucket" # Bucket names must be globally unique

  tags = local.common_tags
}

# Security: Set the bucket ACL to private.
resource "aws_s3_bucket_acl" "data_bucket_acl" {
  bucket = aws_s3_bucket.data_bucket.id
  acl    = "private"
}

# Security: Enable server-side encryption using the same customer-managed KMS key.
resource "aws_s3_bucket_server_side_encryption_configuration" "data_bucket_sse" {
  bucket = aws_s3_bucket.data_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

# Security & Governance: Enable versioning to protect against accidental deletions or overwrites.
resource "aws_s3_bucket_versioning" "data_bucket_versioning" {
  bucket = aws_s3_bucket.data_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security: Block all public access to the data bucket.
resource "aws_s3_bucket_public_access_block" "data_bucket_pab" {
  bucket = aws_s3_bucket.data_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Logging: Configure server access logging for the data bucket.
resource "aws_s3_bucket_logging" "data_bucket_logging" {
  bucket = aws_s3_bucket.data_bucket.id

  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "log/" # As requested, logs will be delivered to this prefix.
}
