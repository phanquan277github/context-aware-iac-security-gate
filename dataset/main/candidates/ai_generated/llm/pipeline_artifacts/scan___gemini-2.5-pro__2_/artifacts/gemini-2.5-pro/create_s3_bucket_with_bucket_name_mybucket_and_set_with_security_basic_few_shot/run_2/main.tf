terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1" # Specify your desired AWS region
}

variable "kms_key_arn" {
  description = "ARN of the KMS key for S3 bucket encryption."
  type        = string
}

variable "logging_bucket_id" {
  description = "The ID of the S3 bucket where access logs will be stored."
  type        = string
}

# --- S3 Bucket and Security Controls ---

resource "aws_s3_bucket" "mybucket" {
  bucket = "mybucket"
}

# Control S3 object ownership and disable ACLs for new objects
resource "aws_s3_bucket_ownership_controls" "mybucket" {
  bucket = aws_s3_bucket.mybucket.id
  rule {
    object_ownership = "BucketOwnerPreferred"
  }
}

# Set the bucket ACL to private
# This depends on ownership controls being set first
resource "aws_s3_bucket_acl" "mybucket" {
  depends_on = [aws_s3_bucket_ownership_controls.mybucket]
  bucket     = aws_s3_bucket.mybucket.id
  acl        = "private"
}

# Block all public access at the bucket level
resource "aws_s3_bucket_public_access_block" "mybucket" {
  bucket = aws_s3_bucket.mybucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enforce server-side encryption at rest using AWS KMS
resource "aws_s3_bucket_server_side_encryption_configuration" "mybucket" {
  bucket = aws_s3_bucket.mybucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = var.kms_key_arn
    }
    bucket_key_enabled = true
  }
}

# Enable detailed access logging for the bucket
resource "aws_s3_bucket_logging" "mybucket" {
  bucket = aws_s3_bucket.mybucket.id

  target_bucket = var.logging_bucket_id
  target_prefix = "s3-access-logs/mybucket/"
}

# Enable object versioning to protect against accidental deletion or modification
resource "aws_s3_bucket_versioning" "mybucket" {
  bucket = aws_s3_bucket.mybucket.id
  versioning_configuration {
    status = "Enabled"
  }
}
