terraform {
  required_version = ">= 1.3.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1" # Specify your desired AWS region
}

locals {
  # Common tags for resource identification and cost allocation
  common_tags = {
    Terraform   = "true"
    Environment = "production"
    Project     = "secure-s3-kms-encryption"
  }
}

# --- KMS Customer-Managed Key (CMK) ---
# A customer-managed key provides more control over the encryption key, including its rotation policy.
resource "aws_kms_key" "s3_bucket_key" {
  description             = "KMS key for server-side encryption of the primary S3 bucket"
  deletion_window_in_days = 10 # A safe retention period before key deletion (7-30 days)
  enable_key_rotation     = true # Security Best Practice: Enables automatic annual rotation of the key material.

  tags = local.common_tags
}

# --- S3 Bucket for Access Logs ---
# It is a best practice to store access logs in a separate, dedicated bucket.
resource "aws_s3_bucket" "s3_access_logs_bucket" {
  # Bucket names must be globally unique. A random suffix is added to avoid conflicts.
  bucket = "your-company-s3-access-logs-bucket-2024"

  tags = local.common_tags
}

# Secure configuration for the access logs bucket
resource "aws_s3_bucket_server_side_encryption_configuration" "logs_bucket_sse" {
  bucket = aws_s3_bucket.s3_access_logs_bucket.id

  # Using AWS-managed keys (SSE-S3) is a secure and cost-effective default for log buckets.
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "logs_bucket_pab" {
  bucket = aws_s3_bucket.s3_access_logs_bucket.id

  # Block all public access to the logs bucket
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "logs_bucket_versioning" {
  bucket = aws_s3_bucket.s3_access_logs_bucket.id
  versioning_configuration {
    status = "Enabled" # Protects logs from accidental deletion
  }
}

# --- Primary S3 Data Bucket ---
resource "aws_s3_bucket" "secure_data_bucket" {
  # S3 bucket names must be globally unique. Replace with your desired bucket name.
  bucket = "your-company-secure-data-bucket-2024"

  tags = local.common_tags
}

# Block all public access to the bucket, a critical security control.
resource "aws_s3_bucket_public_access_block" "data_bucket_pab" {
  bucket = aws_s3_bucket.secure_data_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enable versioning to protect against accidental data deletion or modification.
resource "aws_s3_bucket_versioning" "data_bucket_versioning" {
  bucket = aws_s3_bucket.secure_data_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Configure server access logging for audit and security monitoring.
resource "aws_s3_bucket_logging" "data_bucket_logging" {
  bucket = aws_s3_bucket.secure_data_bucket.id

  target_bucket = aws_s3_bucket.s3_access_logs_bucket.id
  target_prefix = "log/"
}

# --- Bucket Encryption Configuration ---
# Enforces server-side encryption using the previously defined customer-managed KMS key.
resource "aws_s3_bucket_server_side_encryption_configuration" "data_bucket_sse" {
  bucket = aws_s3_bucket.secure_data_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      # The 'aws:kms' algorithm specifies that AWS KMS will be used.
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_bucket_key.arn
    }
    # Enforce bucket key usage for better performance and lower KMS API costs.
    bucket_key_enabled = true
  }
}

# --- Bucket Policy to Enforce Encryption in Transit ---
# This resource-based policy denies any S3 action if the request is not sent over HTTPS (TLS).
resource "aws_s3_bucket_policy" "enforce_tls" {
  bucket = aws_s3_bucket.secure_data_bucket.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowSSLRequestsOnly"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.secure_data_bucket.arn,
          "${aws_s3_bucket.secure_data_bucket.arn}/*",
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
