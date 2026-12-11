terraform {
  required_version = ">= 1.3"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.4"
    }
  }
}

provider "aws" {
  region = "us-east-1" # Change to your desired AWS region
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# Use a random suffix to ensure globally unique S3 bucket names
resource "random_pet" "bucket_suffix" {
  length = 2
}

# --- KMS Key for S3 Encryption ---

# Security: Create a customer-managed KMS key for encrypting S3 data at rest.
# Enables key rotation for added security.
resource "aws_kms_key" "s3_key" {
  description             = "KMS key for encrypting S3 buckets"
  deletion_window_in_days = 10
  enable_key_rotation     = true

  tags = {
    Name = "s3-encryption-key"
  }
}

resource "aws_kms_alias" "s3_key" {
  name          = "alias/s3-encryption-key"
  target_key_id = aws_kms_key.s3_key.key_id
}

# --- Logging Bucket Resources ---

# Security: A dedicated, private bucket to store access logs.
resource "aws_s3_bucket" "access_logs_bucket" {
  bucket = "myapp-access-logs-${data.aws_caller_identity.current.account_id}-${random_pet.bucket_suffix.id}"

  tags = {
    Name = "S3 Access Logs Bucket"
  }
}

# Security: Enforce bucket ownership to disable ACLs, simplifying access control.
# This ensures that the bucket owner automatically owns all objects written to it.
resource "aws_s3_bucket_ownership_controls" "access_logs_bucket" {
  bucket = aws_s3_bucket.access_logs_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# Security: Block all public access to the logging bucket. This is a critical security control.
resource "aws_s3_bucket_public_access_block" "access_logs_bucket" {
  bucket = aws_s3_bucket.access_logs_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security: Enforce server-side encryption using the customer-managed KMS key.
# Bucket Key is enabled for better performance and lower KMS costs.
resource "aws_s3_bucket_server_side_encryption_configuration" "access_logs_bucket" {
  bucket = aws_s3_bucket.access_logs_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    bucket_key_enabled = true
  }
}

# Security: Enable versioning to protect logs from accidental deletion or overwrites.
resource "aws_s3_bucket_versioning" "access_logs_bucket" {
  bucket = aws_s3_bucket.access_logs_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security: A least-privilege policy allowing only the S3 logging service to write logs
# from the specified source bucket into the "log/" prefix.
resource "aws_s3_bucket_policy" "access_logs_bucket" {
  bucket = aws_s3_bucket.access_logs_bucket.id
  policy = data.aws_iam_policy_document.access_logs_bucket.json
  depends_on = [
    aws_s3_bucket_ownership_controls.access_logs_bucket
  ]
}

data "aws_iam_policy_document" "access_logs_bucket" {
  statement {
    sid    = "S3ServerAccessLogsPolicy"
    effect = "Allow"
    principals {
      type        = "Service"
      identifiers = ["logging.s3.amazonaws.com"]
    }
    actions   = ["s3:PutObject"]
    resources = ["${aws_s3_bucket.access_logs_bucket.arn}/log/*"]

    # Condition ensures that logs can only originate from our specific source bucket.
    condition {
      test     = "ArnLike"
      variable = "aws:SourceArn"
      values   = [aws_s3_bucket.source_data_bucket.arn]
    }

    # Condition ensures that logs can only originate from our AWS account.
    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }
}


# --- Source Data Bucket Resources ---

# The primary S3 bucket for which logging will be enabled.
resource "aws_s3_bucket" "source_data_bucket" {
  bucket = "myapp-source-data-${data.aws_caller_identity.current.account_id}-${random_pet.bucket_suffix.id}"

  tags = {
    Name = "S3 Source Data Bucket"
  }
}

# Security: Enforce bucket ownership to disable ACLs, simplifying access control.
resource "aws_s3_bucket_ownership_controls" "source_data_bucket" {
  bucket = aws_s3_bucket.source_data_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# Security: Block all public access to the source data bucket.
resource "aws_s3_bucket_public_access_block" "source_data_bucket" {
  bucket = aws_s3_bucket.source_data_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security: Enforce server-side encryption using the customer-managed KMS key.
resource "aws_s3_bucket_server_side_encryption_configuration" "source_data_bucket" {
  bucket = aws_s3_bucket.source_data_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    bucket_key_enabled = true
  }
}

# Security: Enable versioning as a best practice for data protection and recovery.
resource "aws_s3_bucket_versioning" "source_data_bucket" {
  bucket = aws_s3_bucket.source_data_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}


# --- Logging Configuration ---

# Security: Enable server access logging on the source bucket.
# Logs are delivered to the dedicated logging bucket with the specified prefix.
resource "aws_s3_bucket_logging" "source_data_bucket" {
  bucket = aws_s3_bucket.source_data_bucket.id

  target_bucket = aws_s3_bucket.access_logs_bucket.id
  target_prefix = "log/"

  # Ensure the bucket policy is applied before attempting to configure logging.
  depends_on = [aws_s3_bucket_policy.access_logs_bucket]
}
