terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.5"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

locals {
  # S3 bucket names must be globally unique. A random suffix is added to avoid collisions.
  bucket_name      = "my-bucket"
  random_suffix    = random_string.suffix.result
  s3_bucket_name   = "${local.bucket_name}-${local.random_suffix}"
  s3_logging_bucket_name = "${local.bucket_name}-logs-${local.random_suffix}"
  tags = {
    Terraform   = "true"
    Environment = "production"
    ManagedBy   = "Terraform"
  }
}

resource "random_string" "suffix" {
  length  = 8
  special = false
  upper   = false
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# A Customer Managed Key (CMK) for encrypting all S3 data.
# Key rotation is enabled, and a reasonable deletion window is set.
resource "aws_kms_key" "s3_cmk" {
  description             = "KMS CMK for S3 bucket encryption"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  tags                    = local.tags
}

resource "aws_kms_alias" "s3_cmk_alias" {
  name          = "alias/s3/secure-bucket-key"
  target_key_id = aws_kms_key.s3_cmk.key_id
}

# A dedicated, secure S3 bucket to store access logs.
# This bucket is also encrypted, versioned, and blocks public access.
resource "aws_s3_bucket" "logging_bucket" {
  bucket = local.s3_logging_bucket_name
  tags   = local.tags
}

resource "aws_s3_bucket_acl" "logging_bucket_acl" {
  bucket = aws_s3_bucket.logging_bucket.id
  acl    = "log-delivery-write"
}

resource "aws_s3_bucket_versioning" "logging_bucket_versioning" {
  bucket = aws_s3_bucket.logging_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "logging_bucket_encryption" {
  bucket = aws_s3_bucket.logging_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_cmk.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "logging_bucket_pab" {
  bucket                  = aws_s3_bucket.logging_bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_ownership_controls" "logging_bucket_oc" {
  bucket = aws_s3_bucket.logging_bucket.id
  rule {
    object_ownership = "BucketOwnerPreferred"
  }
}

# The main, highly secure S3 bucket as requested.
resource "aws_s3_bucket" "main" {
  bucket = local.s3_bucket_name
  tags   = local.tags
}

resource "aws_s3_bucket_acl" "main_acl" {
  bucket = aws_s3_bucket.main.id
  acl    = "private"
}

resource "aws_s3_bucket_ownership_controls" "main_oc" {
  bucket = aws_s3_bucket.main.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
  depends_on = [aws_s3_bucket_acl.main_acl]
}

resource "aws_s3_bucket_versioning" "main_versioning" {
  bucket = aws_s3_bucket.main.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "main_encryption" {
  bucket = aws_s3_bucket.main.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_cmk.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "main_pab" {
  bucket                  = aws_s3_bucket.main.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_logging" "main_logging" {
  bucket = aws_s3_bucket.main.id

  target_bucket = aws_s3_bucket.logging_bucket.id
  target_prefix = "log/"
}

resource "aws_s3_bucket_lifecycle_configuration" "main_lifecycle" {
  bucket = aws_s3_bucket.main.id

  rule {
    id     = "default"
    status = "Enabled"

    # Abort uploads that are not complete after 7 days.
    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }

    # Expire noncurrent versions after 30 days to save costs.
    noncurrent_version_expiration {
      noncurrent_days = 30
    }
  }
}

# S3 Bucket Policy to deny a specific IP and enforce encryption in transit (TLS).
resource "aws_s3_bucket_policy" "main_policy" {
  bucket = aws_s3_bucket.main.id
  policy = jsonencode({
    Version = "2012-10-17",
    Id      = "CompliantS3Policy",
    Statement = [
      {
        Sid       = "DenySpecificIP",
        Effect    = "Deny",
        Principal = "*",
        Action    = "s3:*",
        Resource = [
          aws_s3_bucket.main.arn,
          "${aws_s3_bucket.main.arn}/*"
        ],
        Condition = {
          IpAddress = {
            # This is a documentation IP address. Replace with the actual IP to block.
            "aws:SourceIp" = "192.0.2.1/32"
          }
        }
      },
      {
        Sid       = "EnforceTLSTransport",
        Effect    = "Deny",
        Principal = "*",
        Action    = "s3:*",
        Resource = [
          aws_s3_bucket.main.arn,
          "${aws_s3_bucket.main.arn}/*"
        ],
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
      }
    ]
  })
}
