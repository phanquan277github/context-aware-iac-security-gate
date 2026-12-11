terraform {
  required_version = ">= 1.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

# Use a random suffix to ensure the S3 bucket name is globally unique.
resource "random_id" "suffix" {
  byte_length = 8
}

# KMS Key for S3 Bucket Encryption
# A customer-managed key provides more control and auditability over data encryption.
resource "aws_kms_key" "s3_key" {
  description             = "KMS key for S3 bucket encryption"
  deletion_window_in_days = 10
  enable_key_rotation     = true

  tags = {
    Name        = "s3-primary-bucket-key"
    Environment = "production"
  }
}

resource "aws_kms_alias" "s3_key_alias" {
  name          = "alias/s3-primary-bucket-key"
  target_key_id = aws_kms_key.s3_key.key_id
}

# S3 bucket for storing access logs
# It's a security best practice to store access logs in a separate, secure bucket.
resource "aws_s3_bucket" "log_bucket" {
  # Bucket names must be globally unique.
  bucket = "my-s3-access-logs-${random_id.suffix.hex}"

  tags = {
    Name        = "s3-log-bucket"
    Environment = "production"
  }
}

# Secure configuration for the log bucket
resource "aws_s3_bucket_versioning" "log_bucket_versioning" {
  bucket = aws_s3_bucket.log_bucket.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket_encryption" {
  bucket = aws_s3_bucket.log_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "log_bucket_pab" {
  bucket = aws_s3_bucket.log_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Ownership controls to enforce BucketOwnerEnforced for the log bucket, which is best practice.
resource "aws_s3_bucket_ownership_controls" "log_bucket_ownership" {
  bucket = aws_s3_bucket.log_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# Allow S3 logging service to write to the log bucket
data "aws_iam_policy_document" "log_bucket_policy_doc" {
  statement {
    principals {
      type        = "Service"
      identifiers = ["logging.s3.amazonaws.com"]
    }
    actions = ["s3:PutObject"]
    resources = [
      "${aws_s3_bucket.log_bucket.arn}/*"
    ]
    condition {
      test     = "ArnLike"
      variable = "aws:SourceArn"
      values   = [aws_s3_bucket.primary.arn]
    }
    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }
}

resource "aws_s3_bucket_policy" "log_bucket_policy" {
  bucket = aws_s3_bucket.log_bucket.id
  policy = data.aws_iam_policy_document.log_bucket_policy_doc.json
  depends_on = [
    aws_s3_bucket_ownership_controls.log_bucket_ownership
  ]
}

data "aws_caller_identity" "current" {}

# Primary S3 bucket requested by the user
resource "aws_s3_bucket" "primary" {
  # Per the request, use "mybucket". Appending a random suffix to ensure global uniqueness.
  bucket = "mybucket-${random_id.suffix.hex}"

  tags = {
    Name        = "mybucket"
    Environment = "production"
  }
}

# Enforce encryption at rest using our customer-managed KMS key.
resource "aws_s3_bucket_server_side_encryption_configuration" "primary_encryption" {
  bucket = aws_s3_bucket.primary.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

# Enable versioning to protect against accidental deletion or modification.
resource "aws_s3_bucket_versioning" "primary_versioning" {
  bucket = aws_s3_bucket.primary.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Block all public access. This is a critical security control and overrides any ACLs.
resource "aws_s3_bucket_public_access_block" "primary_pab" {
  bucket = aws_s3_bucket.primary.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enable server access logging for security monitoring and auditing.
resource "aws_s3_bucket_logging" "primary_logging" {
  bucket = aws_s3_bucket.primary.id

  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "log/"
}

# Ownership controls as requested by the user.
# NOTE: The modern security best practice is 'BucketOwnerEnforced', which disables ACLs.
# 'BucketOwnerPreferred' is a transitional setting.
resource "aws_s3_bucket_ownership_controls" "primary_ownership" {
  bucket = aws_s3_bucket.primary.id

  rule {
    object_ownership = "BucketOwnerPreferred"
  }
}

# ACL resource as requested.
# NOTE: While this makes the bucket private, the `aws_s3_bucket_public_access_block`
# resource provides a stronger, account-wide guarantee of privacy.
resource "aws_s3_bucket_acl" "primary_acl" {
  bucket = aws_s3_bucket.primary.id
  acl    = "private"

  depends_on = [
    aws_s3_bucket_ownership_controls.primary_ownership,
    aws_s3_bucket_public_access_block.primary_pab,
  ]
}

# Configure a lifecycle policy for cost management and data retention.
resource "aws_s3_bucket_lifecycle_configuration" "primary_lifecycle" {
  bucket = aws_s3_bucket.primary.id

  rule {
    id     = "log"
    status = "Enabled"

    filter {
      prefix = "log/"
    }

    transition {
      days          = 30
      storage_class = "STANDARD_IA"
    }

    transition {
      days          = 60
      storage_class = "GLACIER"
    }

    expiration {
      days = 90
    }
  }

  rule {
    id     = "NoncurrentVersion"
    status = "Enabled"

    # Rule applies to all objects in the bucket
    filter {}

    noncurrent_version_transition {
      noncurrent_days = 30
      storage_class   = "STANDARD_IA"
    }

    noncurrent_version_transition {
      noncurrent_days = 60
      storage_class   = "GLACIER"
    }

    noncurrent_version_expiration {
      noncurrent_days = 90
    }
  }
}
