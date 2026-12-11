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
}

provider "aws" {
  region = "us-east-1"
}

# Provides a random suffix for globally unique resource names.
resource "random_id" "suffix" {
  byte_length = 8
}

# KMS Customer Managed Key (CMK) for S3 encryption.
# AVD-AWS-0065, CKV_AWS_2: KMS key rotation is enabled.
resource "aws_kms_key" "s3_key" {
  description             = "KMS CMK for S3 bucket encryption"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  tags = {
    Name = "s3-cmk-${random_id.suffix.hex}"
  }
}

# --- Secure S3 Bucket for Access Logs ---
# This bucket is required to enable logging on the main bucket and must also be compliant.
resource "aws_s3_bucket" "log_bucket" {
  bucket = "my-secure-access-logs-${random_id.suffix.hex}"
}

# AVD-AWS-0132, CKV2_AWS_62: Enforce bucket owner for log bucket.
resource "aws_s3_bucket_ownership_controls" "log_bucket_ownership" {
  bucket = aws_s3_bucket.log_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# CKV_AWS_53, CKV_AWS_54, CKV_AWS_55, CKV_AWS_56: Block public access for log bucket.
resource "aws_s3_bucket_public_access_block" "log_bucket_pab" {
  bucket                  = aws_s3_bucket.log_bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true

  depends_on = [aws_s3_bucket_ownership_controls.log_bucket_ownership]
}

# CKV_AWS_21, AVD-AWS-0094: Enable versioning for log bucket.
resource "aws_s3_bucket_versioning" "log_bucket_versioning" {
  bucket = aws_s3_bucket.log_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# CKV_AWS_19, AVD-AWS-0088: Configure KMS encryption for log bucket.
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

# CKV_AWS_144, AVD-AWS-0093: Enforce TLS for log bucket.
resource "aws_s3_bucket_policy" "log_bucket_policy" {
  bucket = aws_s3_bucket.log_bucket.id
  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "RequireTLSPolicy"
    Statement = [
      {
        Sid       = "AllowSSLRequestsOnly"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.log_bucket.arn,
          "${aws_s3_bucket.log_bucket.arn}/*",
        ]
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
      },
    ]
  })
}

# --- Main Application S3 Bucket ---
resource "aws_s3_bucket" "main_bucket" {
  # The user's requested bucket name is modified with a random suffix for global uniqueness.
  bucket = "mybucket-${random_id.suffix.hex}"
}

# CKV_AWS_20, CKV2_AWS_62, AVD-AWS-0132:
# Enforces bucket owner ownership, which disables ACLs. This is the modern, secure
# standard, superseding legacy ACL configurations.
resource "aws_s3_bucket_ownership_controls" "main_bucket_ownership" {
  bucket = aws_s3_bucket.main_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# CKV2_AWS_6, CKV_AWS_53, CKV_AWS_54, CKV_AWS_55, CKV_AWS_56, CKV_AWS_143, AVD-AWS-0090
# Explicitly block all public access to ensure the bucket is private.
resource "aws_s3_bucket_public_access_block" "main_bucket_pab" {
  bucket                  = aws_s3_bucket.main_bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true

  # The requested dependency is fulfilled by ensuring ownership controls are applied
  # before the public access block, as this is the correct sequence.
  depends_on = [aws_s3_bucket_ownership_controls.main_bucket_ownership]
}

# CKV_AWS_21, AVD-AWS-0094: Enable versioning to protect against data loss.
resource "aws_s3_bucket_versioning" "main_bucket_versioning" {
  bucket = aws_s3_bucket.main_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# CKV_AWS_19, CKV_AWS_145, AVD-AWS-0088: Enforce server-side encryption with a CMK.
resource "aws_s3_bucket_server_side_encryption_configuration" "main_bucket_sse" {
  bucket = aws_s3_bucket.main_bucket.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    # CKV2_AWS_3: S3 Bucket KMS Key should be enabled to reduce costs and KMS API calls.
    bucket_key_enabled = true
  }
}

# CKV_AWS_18, AVD-AWS-0089: Enable server access logging for security and auditing.
resource "aws_s3_bucket_logging" "main_bucket_logging" {
  bucket = aws_s3_bucket.main_bucket.id

  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "log/"
}

# CKV_AWS_144, AVD-AWS-0093: Enforce encryption in transit (TLS/HTTPS).
resource "aws_s3_bucket_policy" "main_bucket_policy" {
  bucket = aws_s3_bucket.main_bucket.id
  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "RequireTLSPolicy"
    Statement = [
      {
        Sid       = "AllowSSLRequestsOnly"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.main_bucket.arn,
          "${aws_s3_bucket.main_bucket.arn}/*",
        ]
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
      },
    ]
  })
}

# CKV2_AWS_18: Ensure S3 buckets have a lifecycle policy for data management and cost optimization.
resource "aws_s3_bucket_lifecycle_configuration" "main_bucket_lifecycle" {
  bucket = aws_s3_bucket.main_bucket.id

  rule {
    id     = "default"
    status = "Enabled"

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }

    noncurrent_version_transition {
      noncurrent_days = 30
      storage_class   = "STANDARD_IA"
    }

    noncurrent_version_expiration {
      noncurrent_days = 365
    }
  }
}
