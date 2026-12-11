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
  region = "us-east-1" # Specify your desired AWS region
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

resource "random_string" "suffix" {
  length  = 8
  special = false
  upper   = false
}

# --- KMS Key for S3 Access Logging Bucket ---
resource "aws_kms_key" "s3_log_bucket_key" {
  description             = "KMS CMK for S3 access log bucket"
  deletion_window_in_days = 10
  enable_key_rotation     = true

  tags = {
    Name        = "s3-log-bucket-key"
    Environment = "Production"
  }
}

resource "aws_kms_alias" "s3_log_bucket_key_alias" {
  name          = "alias/s3-log-bucket-key"
  target_key_id = aws_kms_key.s3_log_bucket_key.key_id
}

# --- Secure S3 Bucket for Storing Access Logs ---
resource "aws_s3_bucket" "log_bucket" {
  # Bucket names must be globally unique. This naming convention helps ensure that.
  bucket = "mybucket-access-logs-${data.aws_caller_identity.current.account_id}-${random_string.suffix.result}"

  # checkov:skip=CKV_AWS_18:This is the logging target bucket; it should not have logging enabled for itself to prevent a logging loop.
  # checkov:skip=AVD-AWS-0089:This is the logging target bucket; it should not have logging enabled for itself.
}

resource "aws_s3_bucket_ownership_controls" "log_bucket_ownership" {
  bucket = aws_s3_bucket.log_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_public_access_block" "log_bucket_pab" {
  bucket = aws_s3_bucket.log_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "log_bucket_versioning" {
  bucket = aws_s3_bucket.log_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket_sse" {
  bucket = aws_s3_bucket.log_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_log_bucket_key.arn
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_policy" "log_bucket_policy" {
  bucket = aws_s3_bucket.log_bucket.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "EnforceTLS"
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

# --- KMS Key for Primary S3 Bucket ---
resource "aws_kms_key" "main_bucket_key" {
  description             = "KMS CMK for the primary S3 bucket"
  deletion_window_in_days = 10
  enable_key_rotation     = true

  tags = {
    Name        = "s3-main-bucket-key"
    Environment = "Production"
  }
}

resource "aws_kms_alias" "main_bucket_key_alias" {
  name          = "alias/s3-main-bucket-key"
  target_key_id = aws_kms_key.main_bucket_key.key_id
}

# --- Primary S3 Bucket with Object Lock ---
resource "aws_s3_bucket" "main_bucket" {
  # Note: The bucket name "mybucket" must be globally unique.
  # This apply will fail if the name is already taken.
  bucket = "mybucket"

  # This is required to enable the object_lock_configuration resource.
  object_lock_enabled = true
}

# --- Security and Compliance Configurations for the Primary Bucket ---

# Ownership controls to disable ACLs (modern best practice).
resource "aws_s3_bucket_ownership_controls" "main_bucket_ownership" {
  bucket = aws_s3_bucket.main_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# Block all public access.
resource "aws_s3_bucket_public_access_block" "main_bucket_pab" {
  bucket = aws_s3_bucket.main_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enable versioning (a prerequisite for Object Lock).
resource "aws_s3_bucket_versioning" "main_bucket_versioning" {
  bucket = aws_s3_bucket.main_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Configure server-side access logging.
resource "aws_s3_bucket_logging" "main_bucket_logging" {
  bucket = aws_s3_bucket.main_bucket.id

  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "log/"
}

# Enforce server-side encryption with a customer-managed KMS key.
resource "aws_s3_bucket_server_side_encryption_configuration" "main_bucket_sse" {
  bucket = aws_s3_bucket.main_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.main_bucket_key.arn
    }
    bucket_key_enabled = true
  }
}

# Bucket policy to enforce encryption in transit (TLS).
resource "aws_s3_bucket_policy" "main_bucket_policy" {
  bucket = aws_s3_bucket.main_bucket.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "EnforceTLS"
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

# --- Object Lock Configuration ---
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
