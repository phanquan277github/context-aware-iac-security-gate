terraform {
  required_version = ">= 1.2"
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

# Use a random suffix to ensure S3 bucket names are globally unique for this example
resource "random_pet" "bucket_name_suffix" {
  length = 2
}

# Security Control: Create a customer-managed KMS key for S3 encryption.
# This provides more control over the encryption keys than AWS-managed keys.
resource "aws_kms_key" "s3_kms_key" {
  description             = "KMS key for encrypting the primary S3 bucket"
  enable_key_rotation     = true # Security Best Practice: Enable automatic key rotation.
  deletion_window_in_days = 10   # Allow time for recovery before permanent deletion.

  tags = {
    Name        = "s3-primary-bucket-key"
    Environment = "production"
  }
}

# --- Log Bucket Configuration ---
# A separate, secure bucket is required to store access logs.

resource "aws_s3_bucket" "log_bucket" {
  bucket = "app-access-logs-${random_pet.bucket_name_suffix.id}"
}

# Security Control: Explicitly set the log bucket ACL to private.
resource "aws_s3_bucket_acl" "log_bucket_acl" {
  bucket = aws_s3_bucket.log_bucket.id
  acl    = "private"
}

# Security Control: Block all public access for the log bucket.
resource "aws_s3_bucket_public_access_block" "log_bucket_pab" {
  bucket = aws_s3_bucket.log_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enable server-side encryption for the log bucket (using AWS-managed S3 keys).
resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket_sse" {
  bucket = aws_s3_bucket.log_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Security Control: Enable versioning for the log bucket to prevent accidental deletion of logs.
resource "aws_s3_bucket_versioning" "log_bucket_versioning" {
  bucket = aws_s3_bucket.log_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# --- Primary Application Bucket Configuration ---

resource "aws_s3_bucket" "main_bucket" {
  bucket = "secure-app-data-${random_pet.bucket_name_suffix.id}"

  tags = {
    Name        = "secure-app-data-bucket"
    Environment = "production"
  }
}

# Security Control: Explicitly set the bucket ACL to private.
resource "aws_s3_bucket_acl" "main_bucket_acl" {
  bucket = aws_s3_bucket.main_bucket.id
  acl    = "private"
}

# Security Control: Block all public access to the S3 bucket to prevent data exposure.
resource "aws_s3_bucket_public_access_block" "main_bucket_pab" {
  bucket = aws_s3_bucket.main_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enforce server-side encryption using the customer-managed KMS key.
resource "aws_s3_bucket_server_side_encryption_configuration" "main_bucket_sse" {
  bucket = aws_s3_bucket.main_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_kms_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true # Reduces KMS API calls and cost without reducing security.
  }
}

# Security Control: Enable object versioning to protect against accidental deletion or overwrites.
resource "aws_s3_bucket_versioning" "main_bucket_versioning" {
  bucket = aws_s3_bucket.main_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security Control: Enable S3 server access logging for audit and monitoring.
resource "aws_s3_bucket_logging" "main_bucket_logging" {
  bucket = aws_s3_bucket.main_bucket.id

  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "log/"
}

# Security Control: Reject any uploads that are not sent over a secure transport (HTTPS).
resource "aws_s3_bucket_policy" "main_bucket_enforce_tls" {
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
      }
    ]
  })
}
