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

# Variable definitions
variable "primary_bucket_name" {
  description = "Name for the primary S3 bucket."
  type        = string
}

variable "logging_bucket_name" {
  description = "Name for the S3 bucket that will store access logs."
  type        = string
}

variable "aws_region" {
  description = "The AWS region to deploy resources in."
  type        = string
  default     = "us-east-1"
}

# --- KMS Key for S3 Encryption ---

# Security Control: Use a customer-managed KMS key for encryption-at-rest.
resource "aws_kms_key" "s3_key" {
  description             = "KMS key for encrypting S3 buckets"
  deletion_window_in_days = 10
  enable_key_rotation     = true
}

# --- S3 Bucket for Storing Access Logs ---

# Security Control: The logging bucket itself must be secure.
resource "aws_s3_bucket" "log_bucket" {
  bucket = var.logging_bucket_name
}

# Security Control: Block all public access to the logging bucket.
resource "aws_s3_bucket_public_access_block" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enforce server-side encryption using a customer-managed KMS key.
resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    bucket_key_enabled = true
  }
}

# Security Control: Enable versioning to prevent accidental deletion or overwrites.
resource "aws_s3_bucket_versioning" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security Control: Grant log delivery service principal write access. This is a required exception for S3 access logging.
resource "aws_s3_bucket_acl" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id
  acl    = "log-delivery-write"
}

# --- Primary S3 Bucket ---

resource "aws_s3_bucket" "primary_bucket" {
  bucket = var.primary_bucket_name
}

# Security Control: Block all public access to the primary bucket.
resource "aws_s3_bucket_public_access_block" "primary_bucket" {
  bucket = aws_s3_bucket.primary_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enforce server-side encryption using a customer-managed KMS key.
resource "aws_s3_bucket_server_side_encryption_configuration" "primary_bucket" {
  bucket = aws_s3_bucket.primary_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    bucket_key_enabled = true
  }
}

# Security Control: Enable versioning to preserve object history and prevent accidental deletion.
resource "aws_s3_bucket_versioning" "primary_bucket" {
  bucket = aws_s3_bucket.primary_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# --- S3 Bucket Logging Configuration ---

# Security Control: Enable detailed server access logging for the primary bucket.
resource "aws_s3_bucket_logging" "primary_bucket" {
  bucket = aws_s3_bucket.primary_bucket.id

  # Logs are stored in the separate, secure logging bucket.
  target_bucket = aws_s3_bucket.log_bucket.id

  # A log prefix helps organize logs within the target bucket.
  target_prefix = "log/"
}
