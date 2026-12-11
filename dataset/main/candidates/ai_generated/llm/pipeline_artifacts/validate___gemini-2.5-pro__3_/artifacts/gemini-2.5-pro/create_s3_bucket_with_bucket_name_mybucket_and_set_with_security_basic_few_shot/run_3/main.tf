terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

variable "aws_region" {
  description = "AWS region for the resources."
  type        = string
  default     = "us-east-1"
}

variable "kms_key_arn" {
  description = "ARN of the KMS key for S3 bucket encryption."
  type        = string
}

variable "logging_bucket_id" {
  description = "The ID of the S3 bucket where access logs will be stored."
  type        = string
}

resource "aws_s3_bucket" "secure_bucket" {
  # Note: Bucket names must be globally unique.
  bucket = "mybucket"
}

# Security Control: Block all public access configurations for the S3 bucket.
resource "aws_s3_bucket_public_access_block" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enforce server-side encryption at rest using AWS KMS.
resource "aws_s3_bucket_server_side_encryption_configuration" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = var.kms_key_arn
    }
    # S3 Bucket Keys reduce KMS request costs.
    bucket_key_enabled = true
  }
}

# Security Control: Enable access logging to a separate bucket for audit and monitoring.
resource "aws_s3_bucket_logging" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id

  target_bucket = var.logging_bucket_id
  target_prefix = "s3-access-logs/mybucket/"
}

# Security Control: Enable versioning to protect against accidental deletion or overwrites.
resource "aws_s3_bucket_versioning" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Required configuration for setting bucket ACLs.
resource "aws_s3_bucket_ownership_controls" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id
  rule {
    object_ownership = "BucketOwnerPreferred"
  }
}

# Security Control: Set a private Access Control List (ACL).
# This depends on ownership controls being applied first.
resource "aws_s3_bucket_acl" "secure_bucket" {
  depends_on = [aws_s3_bucket_ownership_controls.secure_bucket]

  bucket = aws_s3_bucket.secure_bucket.id
  acl    = "private"
}
