terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.5"
    }
  }
  required_version = ">= 1.5"
}

provider "aws" {
  region = "us-east-1" # Specify your desired region
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}
data "aws_canonical_user_id" "current" {}

resource "random_string" "suffix" {
  length  = 8
  special = false
  upper   = false
}

# KMS Customer Managed Key (CMK) for S3 encryption
# AVD-AWS-0065, CKV_AWS_33: Ensure rotation for customer created KMS keys is enabled
resource "aws_kms_key" "s3_key" {
  description             = "KMS CMK for S3 bucket encryption"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  tags = {
    Name = "s3-encryption-key"
  }
}

resource "aws_kms_alias" "s3_key_alias" {
  name          = "alias/s3/secure-bucket-key"
  target_key_id = aws_kms_key.s3_key.key_id
}

# S3 bucket to store server access logs
# This bucket must also be secure and compliant
resource "aws_s3_bucket" "log_bucket" {
  bucket = "test-bucket-logs-${random_string.suffix.result}"

  lifecycle {
    prevent_destroy = true
  }
}

# CKV_AWS_21, AVD-AWS-0090: Ensure S3 bucket has versioning enabled
resource "aws_s3_bucket_versioning" "log_bucket_versioning" {
  bucket = aws_s3_bucket.log_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# CKV_AWS_19, CKV_AWS_145, AVD-AWS-0087, AVD-AWS-0094: S3 encryption with CMK
resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket_sse" {
  bucket = aws_s3_bucket.log_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    bucket_key_enabled = true
  }
}

# CKV2_AWS_6, AVD-AWS-0093: Block all public access
resource "aws_s3_bucket_public_access_block" "log_bucket_pab" {
  bucket = aws_s3_bucket.log_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# AVD-AWS-0132: Disable ACLs in favor of IAM policies
resource "aws_s3_bucket_ownership_controls" "log_bucket_ownership" {
  bucket = aws_s3_bucket.log_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# Required for S3 access logging service principal
resource "aws_s3_bucket_acl" "log_bucket_acl" {
  depends_on = [aws_s3_bucket_ownership_controls.log_bucket_ownership]
  bucket     = aws_s3_bucket.log_bucket.id
  acl        = "log-delivery-write"
}

# Main S3 Bucket for application data
resource "aws_s3_bucket" "main_bucket" {
  bucket = "test-bucket-${random_string.suffix.result}"
  tags = {
    Name        = "test-bucket"
    Environment = "production"
  }

  lifecycle {
    prevent_destroy = true
  }
}

# CKV_AWS_144, AVD-AWS-0132: BucketOwnerEnforced is recommended over ACLs
resource "aws_s3_bucket_ownership_controls" "main_bucket_ownership" {
  bucket = aws_s3_bucket.main_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# CKV_AWS_57: An S3 bucket ACL should be configured to prevent public access
# We enforce "private" here, but BucketOwnerEnforced and the Public Access Block are the primary controls.
resource "aws_s3_bucket_acl" "main_bucket_acl" {
  depends_on = [aws_s3_bucket_ownership_controls.main_bucket_ownership]
  bucket     = aws_s3_bucket.main_bucket.id
  acl        = "private"
}

# CKV_AWS_21, AVD-AWS-0090: Ensure S3 bucket has versioning enabled
resource "aws_s3_bucket_versioning" "main_bucket_versioning" {
  bucket = aws_s3_bucket.main_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# CKV2_AWS_6, AVD-AWS-0093: Block all public access
resource "aws_s3_bucket_public_access_block" "main_bucket_pab" {
  bucket = aws_s3_bucket.main_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# CKV_AWS_19, CKV_AWS_145, AVD-AWS-0087, AVD-AWS-0094: S3 encryption with CMK
resource "aws_s3_bucket_server_side_encryption_configuration" "main_bucket_sse" {
  bucket = aws_s3_bucket.main_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    bucket_key_enabled = true
  }
}

# CKV_AWS_18, AVD-AWS-0089: Ensure S3 bucket has server access logging enabled
resource "aws_s3_bucket_logging" "main_bucket_logging" {
  bucket = aws_s3_bucket.main_bucket.id

  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "log/"
}

# AVD-AWS-0091: S3 Encryption should be enforced in transit
# CKV_AWS_55: S3 buckets should have policies
resource "aws_s3_bucket_policy" "main_bucket_policy" {
  bucket = aws_s3_bucket.main_bucket.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowSSLRequestsOnly"
        Action    = "s3:*"
        Effect    = "Deny"
        Resource = [
          aws_s3_bucket.main_bucket.arn,
          "${aws_s3_bucket.main_bucket.arn}/*",
        ]
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
        Principal = "*"
      },
    ]
  })
}

# CKV_AWS_54: S3 buckets should have lifecycle policies
resource "aws_s3_bucket_lifecycle_configuration" "main_bucket_lifecycle" {
  bucket = aws_s3_bucket.main_bucket.id

  rule {
    id = "main-lifecycle-rule"

    filter {} # Apply to all objects

    status = "Enabled"

    # Clean up non-current (old) versions after 90 days
    noncurrent_version_expiration {
      noncurrent_days = 90
    }

    # Transition current versions to Intelligent-Tiering
    transition {
      days          = 30
      storage_class = "INTELLIGENT_TIERING"
    }

    # Transition non-current versions to Glacier Instant Retrieval
    noncurrent_version_transition {
      noncurrent_days = 30
      storage_class   = "GLACIER_IR"
    }

    # Clean up incomplete multipart uploads after 7 days
    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}
