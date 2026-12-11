terraform {
  required_version = ">= 1.5.0"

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

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

resource "random_pet" "suffix" {
  length = 2
}

# KMS Customer Managed Key for the main S3 bucket's data
resource "aws_kms_key" "main_s3_key" {
  description             = "KMS CMK for main S3 bucket server-side encryption"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  policy                  = data.aws_iam_policy_document.kms_key_policy.json

  tags = {
    Name = "s3-main-data-key"
  }
}

# KMS Customer Managed Key for the S3 access logs bucket
resource "aws_kms_key" "logging_s3_key" {
  description             = "KMS CMK for S3 access logs bucket server-side encryption"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  policy                  = data.aws_iam_policy_document.kms_key_policy.json

  tags = {
    Name = "s3-access-logs-key"
  }
}

# Least-privilege KMS key policy granting admin access to the account root
data "aws_iam_policy_document" "kms_key_policy" {
  statement {
    sid    = "Enable IAM User Permissions"
    effect = "Allow"
    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"]
    }
    actions   = ["kms:*"]
    resources = ["*"]
  }
}

# A dedicated, secure bucket to store access logs
resource "aws_s3_bucket" "logging_bucket" {
  bucket = "app-access-logs-${data.aws_caller_identity.current.account_id}-${random_pet.suffix.id}"
}

# Enforce encryption at rest for the logging bucket using its dedicated CMK
resource "aws_s3_bucket_server_side_encryption_configuration" "logging_bucket_sse" {
  bucket = aws_s3_bucket.logging_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.logging_s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

# Enable versioning on the logging bucket
resource "aws_s3_bucket_versioning" "logging_bucket_versioning" {
  bucket = aws_s3_bucket.logging_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Block all public access to the logging bucket
resource "aws_s3_bucket_public_access_block" "logging_bucket_pab" {
  bucket                  = aws_s3_bucket.logging_bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Required for S3 access logging to write to the bucket
resource "aws_s3_bucket_ownership_controls" "logging_bucket_oc" {
  bucket = aws_s3_bucket.logging_bucket.id
  rule {
    object_ownership = "BucketOwnerPreferred"
  }
}

# Grant log delivery service permissions to write to the logging bucket
resource "aws_s3_bucket_acl" "logging_bucket_acl" {
  depends_on = [aws_s3_bucket_ownership_controls.logging_bucket_oc]
  bucket     = aws_s3_bucket.logging_bucket.id
  acl        = "log-delivery-write"
}

# Enforce encryption in transit for the logging bucket
resource "aws_s3_bucket_policy" "logging_bucket_tls_policy" {
  bucket = aws_s3_bucket.logging_bucket.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowSSLRequestsOnly"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.logging_bucket.arn,
          "${aws_s3_bucket.logging_bucket.arn}/*",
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


# The main, secure S3 bucket
resource "aws_s3_bucket" "main_bucket" {
  bucket = "secure-application-data-${data.aws_caller_identity.current.account_id}-${random_pet.suffix.id}"

  # This flag must be set at creation to enable object lock configuration
  object_lock_enabled = true
}

# Enforce encryption at rest for the main bucket using its dedicated CMK
resource "aws_s3_bucket_server_side_encryption_configuration" "main_bucket_sse" {
  bucket = aws_s3_bucket.main_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.main_s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    # S3 Bucket Key reduces KMS costs and improves performance
    bucket_key_enabled = true
  }
}

# Enable versioning, which is a prerequisite for object lock and a security best practice
resource "aws_s3_bucket_versioning" "main_bucket_versioning" {
  bucket = aws_s3_bucket.main_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Block all public access configurations for the main bucket
resource "aws_s3_bucket_public_access_block" "main_bucket_pab" {
  bucket                  = aws_s3_bucket.main_bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enable server access logging, targeting the dedicated logging bucket
resource "aws_s3_bucket_logging" "main_bucket_logging" {
  bucket        = aws_s3_bucket.main_bucket.id
  target_bucket = aws_s3_bucket.logging_bucket.id
  target_prefix = "logs/"
}

# Enforce encryption in transit (TLS/SSL) for the main bucket
resource "aws_s3_bucket_policy" "main_bucket_tls_policy" {
  bucket = aws_s3_bucket.main_bucket.id
  policy = jsonencode({
    Version = "2012-10-17"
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

# Configure lifecycle rules for data retention and cost management
resource "aws_s3_bucket_lifecycle_configuration" "main_bucket_lifecycle" {
  bucket = aws_s3_bucket.main_bucket.id

  rule {
    id     = "main-lifecycle-rule"
    status = "Enabled"

    # Clean up old, non-current object versions after 90 days
    noncurrent_version_expiration {
      noncurrent_days = 90
    }

    # Clean up expired object delete markers to improve performance
    expiration {
      expired_object_delete_marker = true
    }

    # Abort multipart uploads that have not completed in 7 days
    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}

# Configure Object Lock for Write-Once-Read-Many (WORM) compliance
resource "aws_s3_bucket_object_lock_configuration" "main_bucket_object_lock" {
  bucket = aws_s3_bucket.main_bucket.id

  rule {
    default_retention {
      mode = "COMPLIANCE"
      days = 30
    }
  }

  depends_on = [aws_s3_bucket_versioning.main_bucket_versioning]
}
