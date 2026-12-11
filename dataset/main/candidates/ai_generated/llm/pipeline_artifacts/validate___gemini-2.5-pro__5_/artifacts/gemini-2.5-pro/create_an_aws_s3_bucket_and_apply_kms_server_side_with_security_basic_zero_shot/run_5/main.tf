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

# Use a random pet name to ensure bucket names are globally unique
resource "random_pet" "bucket_suffix" {
  length = 2
}

# Local variables for consistent naming and tagging
locals {
  bucket_name     = "secure-app-data-${random_pet.bucket_suffix.id}"
  log_bucket_name = "secure-app-logs-${random_pet.bucket_suffix.id}"
  tags = {
    Environment = "Production"
    ManagedBy   = "Terraform"
    Project     = "SecureS3"
  }
}

# --- KMS Key for S3 Bucket Encryption ---

# Security Control: A customer-managed KMS key for encrypting the S3 bucket objects.
resource "aws_kms_key" "s3_key" {
  description             = "KMS key for encrypting ${local.bucket_name}"
  deletion_window_in_days = 7    # Minimum recommended deletion window is 7 days.
  enable_key_rotation     = true # Security Best Practice: Enable automatic key rotation.

  tags = local.tags
}

# An alias for the KMS key to provide a friendly name.
resource "aws_kms_alias" "s3_key_alias" {
  name          = "alias/s3/${local.bucket_name}"
  target_key_id = aws_kms_key.s3_key.key_id
}

# --- S3 Bucket for Access Logs ---

# A dedicated S3 bucket to store access logs from the primary bucket.
resource "aws_s3_bucket" "log_bucket" {
  bucket = local.log_bucket_name

  tags = local.tags
}

# Security Control: Apply Block Public Access settings to the log bucket.
resource "aws_s3_bucket_public_access_block" "log_bucket_pab" {
  bucket = aws_s3_bucket.log_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enable server-side encryption for the log bucket.
resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket_sse" {
  bucket = aws_s3_bucket.log_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256" # Using AES256 for log bucket encryption is sufficient and cost-effective.
    }
  }
}

# Security Control: Enable versioning on the log bucket to prevent accidental deletion or tampering.
resource "aws_s3_bucket_versioning" "log_bucket_versioning" {
  bucket = aws_s3_bucket.log_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Required for setting ACLs on buckets created after April 2023
resource "aws_s3_bucket_ownership_controls" "log_bucket_owner" {
  bucket = aws_s3_bucket.log_bucket.id
  rule {
    object_ownership = "BucketOwnerPreferred"
  }
}

# Grant S3 Log Delivery service principal permissions to write logs to this bucket.
resource "aws_s3_bucket_acl" "log_bucket_acl" {
  depends_on = [aws_s3_bucket_ownership_controls.log_bucket_owner]
  bucket     = aws_s3_bucket.log_bucket.id
  acl        = "log-delivery-write"
}


# --- Primary S3 Bucket ---

# The main S3 bucket for application data.
resource "aws_s3_bucket" "data_bucket" {
  bucket = local.bucket_name

  tags = local.tags
}

# Security Control: Apply server-side encryption using the customer-managed KMS key.
resource "aws_s3_bucket_server_side_encryption_configuration" "data_bucket_sse" {
  bucket = aws_s3_bucket.data_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    # Security Control: Enable S3 Bucket Key to reduce requests to KMS and lower costs.
    bucket_key_enabled = true
  }
}

# Security Control: Block all public access to the bucket.
resource "aws_s3_bucket_public_access_block" "data_bucket_pab" {
  bucket = aws_s3_bucket.data_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enable versioning to protect against accidental object deletion or overwrite.
resource "aws_s3_bucket_versioning" "data_bucket_versioning" {
  bucket = aws_s3_bucket.data_bucket.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Security Control: Enable access logging for audit and security analysis.
resource "aws_s3_bucket_logging" "data_bucket_logging" {
  bucket = aws_s3_bucket.data_bucket.id

  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "log/"
}

# Security Control: Enforce encryption in transit (TLS/HTTPS).
# This policy denies any S3 action if the request is not made over a secure transport.
resource "aws_s3_bucket_policy" "data_bucket_policy" {
  bucket = aws_s3_bucket.data_bucket.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "EnforceSSL"
        Effect    = "Deny"
        Principal = "*" # This applies to all principals making requests
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.data_bucket.arn,
          "${aws_s3_bucket.data_bucket.arn}/*",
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
