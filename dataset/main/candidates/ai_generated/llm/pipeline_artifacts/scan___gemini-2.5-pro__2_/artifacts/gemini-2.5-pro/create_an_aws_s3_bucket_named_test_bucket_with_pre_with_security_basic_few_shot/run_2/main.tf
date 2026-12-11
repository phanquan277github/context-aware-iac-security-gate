# Provider configuration for AWS
provider "aws" {
  region = var.aws_region
}

# --- Variables ---

variable "aws_region" {
  description = "The AWS region where resources will be created."
  type        = string
  default     = "us-east-1"
}

variable "bucket_name" {
  description = "The name of the S3 bucket. Must be globally unique."
  type        = string
  default     = "test-bucket"
}

variable "logging_bucket_id" {
  description = "The ID of the S3 bucket where access logs will be stored. This must be a different bucket."
  type        = string
}

# --- S3 Bucket and Security Configurations ---

# Main S3 bucket resource.
# Object Lock is enabled at creation for data immutability (WORM model).
resource "aws_s3_bucket" "secure_bucket" {
  bucket              = var.bucket_name
  object_lock_enabled = true
}

# Controls access by setting a private Access Control List (ACL).
# This is a legacy setting, but aws_s3_bucket_public_access_block is the modern primary control.
resource "aws_s3_bucket_acl" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id
  acl    = "private"
}

# Enables versioning to protect against accidental object deletion or overwrites.
# This is a prerequisite for Object Lock.
resource "aws_s3_bucket_versioning" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Blocks all current and future public access to the bucket and its objects.
resource "aws_s3_bucket_public_access_block" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enforces server-side encryption for all new objects stored in the bucket.
# Uses AES256 encryption as requested.
resource "aws_s3_bucket_server_side_encryption_configuration" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Enables access logging for security auditing and monitoring.
# Logs are sent to a separate, dedicated bucket.
resource "aws_s3_bucket_logging" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id

  target_bucket = var.logging_bucket_id
  target_prefix = "s3-access-logs/${var.bucket_name}/"
}

# Configures Object Lock rules as a preventive destruction measure.
# Sets a default retention period for objects, preventing their deletion or modification.
resource "aws_s3_bucket_object_lock_configuration" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id

  rule {
    default_retention {
      mode = "COMPLIANCE" # Use 'GOVERNANCE' for more flexibility.
      days = 30
    }
  }

  depends_on = [aws_s3_bucket_versioning.secure_bucket]
}
