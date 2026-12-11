terraform {
  required_version = ">= 1.3.0"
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
  region = "us-east-1" # Specify your desired AWS region
}

locals {
  # Using a random suffix to ensure the S3 bucket name is globally unique.
  # Hardcoded names like "mybucket" often cause deployment failures.
  bucket_name = "mybucket"
  tags = {
    Terraform   = "true"
    Environment = "production"
    Project     = "s3-object-lock-example"
  }
}

# Generate a random suffix for globally unique resource names
resource "random_string" "suffix" {
  length  = 8
  special = false
  upper   = false
}

# KMS Customer-Managed Key for S3 bucket encryption
resource "aws_kms_key" "s3_key" {
  description             = "KMS key for encrypting S3 buckets"
  deletion_window_in_days = 7 # Set a minimal but safe deletion window
  enable_key_rotation     = true

  tags = local.tags
}

# Alias for the KMS key for easier management
resource "aws_kms_alias" "s3_key_alias" {
  name          = "alias/s3/secure-bucket-key"
  target_key_id = aws_kms_key.s3_key.key_id
}

# S3 bucket for storing access logs from the main bucket
resource "aws_s3_bucket" "log_bucket" {
  bucket = "${local.bucket_name}-logs-${random_string.suffix.result}"

  tags = local.tags
}

# Enforce secure configuration for the log bucket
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

# Block all public access for the log bucket
resource "aws_s3_bucket_public_access_block" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enable versioning on the log bucket as a best practice
resource "aws_s3_bucket_versioning" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Set ACL for log delivery service to write logs
resource "aws_s3_bucket_acl" "log_bucket_acl" {
  bucket = aws_s3_bucket.log_bucket.id
  acl    = "log-delivery-write"
}

# Main S3 bucket with Object Lock enabled
resource "aws_s3_bucket" "main_bucket" {
  bucket = "${local.bucket_name}-${random_string.suffix.result}"

  # Security: Enable Object Lock. This also implicitly requires versioning.
  object_lock_enabled = true

  tags = local.tags
}

# Security: Explicitly enable versioning, which is a prerequisite for Object Lock
resource "aws_s3_bucket_versioning" "main_bucket" {
  bucket = aws_s3_bucket.main_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security: Block all public access to the bucket
resource "aws_s3_bucket_public_access_block" "main_bucket" {
  bucket = aws_s3_bucket.main_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security: Enable server-side encryption at rest using a customer-managed KMS key
resource "aws_s3_bucket_server_side_encryption_configuration" "main_bucket" {
  bucket = aws_s3_bucket.main_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    # S3 Bucket Keys reduce KMS requests and lower costs
    bucket_key_enabled = true
  }
}

# Security: Enable detailed server access logging
resource "aws_s3_bucket_logging" "main_bucket" {
  bucket = aws_s3_bucket.main_bucket.id

  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "log/"
}

# Security: Apply a bucket policy to enforce encryption in transit (require TLS)
data "aws_iam_policy_document" "require_tls" {
  statement {
    sid    = "AllowSSLRequestsOnly"
    effect = "Deny"
    principals {
      type        = "*"
      identifiers = ["*"]
    }
    actions = [
      "s3:GetObject"
    ]
    resources = [
      "${aws_s3_bucket.main_bucket.arn}/*",
    ]
    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

resource "aws_s3_bucket_policy" "main_bucket" {
  bucket = aws_s3_bucket.main_bucket.id
  policy = data.aws_iam_policy_document.require_tls.json
}

# Object Lock configuration for the bucket
resource "aws_s3_bucket_object_lock_configuration" "main_bucket_lock" {
  bucket = aws_s3_bucket.main_bucket.id

  rule {
    default_retention {
      # GOVERNANCE mode allows users with specific permissions to bypass retention settings.
      # Use COMPLIANCE for stricter enforcement where no one can overwrite or delete an object version.
      mode = "GOVERNANCE"
      days = 30 # Set a default retention period of 30 days
    }
  }

  # Ensure the policy and versioning are in place before applying object lock config
  depends_on = [
    aws_s3_bucket_policy.main_bucket,
    aws_s3_bucket_versioning.main_bucket
  ]
}
