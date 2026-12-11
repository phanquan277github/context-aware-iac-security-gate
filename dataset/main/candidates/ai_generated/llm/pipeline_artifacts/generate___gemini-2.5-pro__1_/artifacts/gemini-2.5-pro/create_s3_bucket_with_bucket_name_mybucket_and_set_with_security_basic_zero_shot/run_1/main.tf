terraform {
  required_version = ">= 1.3.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.1"
    }
  }
}

provider "aws" {
  region = "us-east-1" # Specify your desired AWS region
}

# Use a random suffix to ensure the S3 bucket name is globally unique
resource "random_id" "suffix" {
  byte_length = 8
}

# Standard tags for resource identification and cost allocation
locals {
  standard_tags = {
    Terraform   = "true"
    Environment = "production"
    ManagedBy   = "Terraform-Security-Generator"
  }
}

# KMS Key for S3 Bucket Encryption
# Security: Using a customer-managed key provides more control over data encryption.
resource "aws_kms_key" "s3_key" {
  description             = "KMS key for S3 bucket encryption"
  deletion_window_in_days = 10
  enable_key_rotation     = true
  tags                    = local.standard_tags
}

resource "aws_kms_alias" "s3_key_alias" {
  name          = "alias/s3/mybucket-key"
  target_key_id = aws_kms_key.s3_key.key_id
}

# S3 bucket to store access logs from the main bucket
# Security: Segregating logs into a separate, secure bucket is a best practice.
resource "aws_s3_bucket" "log_bucket" {
  bucket = "mybucket-access-logs-${random_id.suffix.hex}"
  tags   = local.standard_tags
}

# Security: Prevent accidental public exposure of the log bucket.
resource "aws_s3_bucket_public_access_block" "log_bucket" {
  bucket                  = aws_s3_bucket.log_bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security: Server-side encryption for the log bucket.
resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Security: Enable versioning on the log bucket to prevent accidental deletion or tampering of logs.
resource "aws_s3_bucket_versioning" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security: Allow the S3 logging service principal to write objects to the log bucket.
resource "aws_s3_bucket_policy" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowS3LoggingService"
        Effect    = "Allow"
        Principal = { Service = "logging.s3.amazonaws.com" }
        Action    = "s3:PutObject"
        Resource  = "${aws_s3_bucket.log_bucket.arn}/*"
        Condition = {
          ArnLike = {
            "aws:SourceArn" = aws_s3_bucket.this.arn
          }
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
        }
      }
    ]
  })
}

# Data S3 Bucket
resource "aws_s3_bucket" "this" {
  bucket = "mybucket-${random_id.suffix.hex}"
  tags   = local.standard_tags
}

# Security: Enforce encryption in transit by denying any non-HTTPS requests.
resource "aws_s3_bucket_policy" "this_enforce_tls" {
  bucket = aws_s3_bucket.this.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "EnforceTLS"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource  = [
          aws_s3_bucket.this.arn,
          "${aws_s3_bucket.this.arn}/*"
        ]
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
      }
    ]
  })
}

# Security: Enable server-side encryption at rest using the customer-managed KMS key.
resource "aws_s3_bucket_server_side_encryption_configuration" "this" {
  bucket = aws_s3_bucket.this.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    bucket_key_enabled = true
  }
}

# Security: Block all public access to the bucket. This is a critical security control.
resource "aws_s3_bucket_public_access_block" "this" {
  bucket = aws_s3_bucket.this.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security: Enable versioning to protect against accidental deletion and to retain object history.
resource "aws_s3_bucket_versioning" "this" {
  bucket = aws_s3_bucket.this.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security: Enable access logging to capture all requests made to the bucket.
resource "aws_s3_bucket_logging" "this" {
  bucket        = aws_s3_bucket.this.id
  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "logs/"
}

# Security: Define object lifecycle for cost management and data retention.
resource "aws_s3_bucket_lifecycle_configuration" "this" {
  bucket = aws_s3_bucket.this.id

  rule {
    id     = "archive-and-expire"
    status = "Enabled"

    filter {}

    transition {
      days          = 30
      storage_class = "STANDARD_IA"
    }

    transition {
      days          = 90
      storage_class = "GLACIER_IR"
    }

    expiration {
      days = 365
    }

    noncurrent_version_transition {
      noncurrent_days = 30
      storage_class   = "GLACIER"
    }

    noncurrent_version_expiration {
      noncurrent_days = 90
    }
  }
}

# Ownership Controls as requested by the user.
# NOTE: "BucketOwnerEnforced" is the modern, recommended setting for new buckets
# as it disables ACLs entirely in favor of simpler, more secure IAM-based policies.
# "BucketOwnerPreferred" is used here as a transitional setting as per the request.
resource "aws_s3_bucket_ownership_controls" "this" {
  bucket = aws_s3_bucket.this.id
  rule {
    object_ownership = "BucketOwnerPreferred"
  }
}

# ACL resource as requested by the user.
# Security: This sets the legacy Access Control List to 'private'.
# This configuration depends on the ownership controls being set first.
resource "aws_s3_bucket_acl" "this" {
  bucket = aws_s3_bucket.this.id
  acl    = "private"

  depends_on = [
    aws_s3_bucket_ownership_controls.this,
  ]
}

# Data source to get the current account ID for policy conditions
data "aws_caller_identity" "current" {}
