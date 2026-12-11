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

# Use a random suffix to ensure S3 bucket names are globally unique
resource "random_pet" "suffix" {
  length = 2
}

# KMS Key for S3 bucket encryption
# This is a customer-managed key (CMK) providing granular control over encryption.
resource "aws_kms_key" "s3_key" {
  description             = "KMS key for encrypting the primary S3 bucket"
  deletion_window_in_days = 7 # Set a minimal but safe deletion window to prevent accidental data loss
  enable_key_rotation     = true

  tags = {
    Name      = "s3-primary-bucket-key"
    ManagedBy = "Terraform"
  }
}

# S3 bucket to store access logs for the primary bucket
resource "aws_s3_bucket" "log_bucket" {
  bucket = "app-access-logs-${random_pet.suffix.id}"

  tags = {
    Name      = "app-access-logs"
    ManagedBy = "Terraform"
  }
}

# Enforce private access control for the log bucket
resource "aws_s3_bucket_acl" "log_bucket_acl" {
  bucket = aws_s3_bucket.log_bucket.id
  acl    = "log-delivery-write"
}

# Enable versioning on the log bucket to preserve log file history
resource "aws_s3_bucket_versioning" "log_bucket_versioning" {
  bucket = aws_s3_bucket.log_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Block all public access to the log bucket
resource "aws_s3_bucket_public_access_block" "log_bucket_pab" {
  bucket = aws_s3_bucket.log_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Apply server-side encryption to the log bucket using an AWS-managed key
resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket_sse" {
  bucket = aws_s3_bucket.log_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# The primary S3 bucket
resource "aws_s3_bucket" "main" {
  bucket = "secure-app-data-${random_pet.suffix.id}"

  tags = {
    Name      = "secure-app-data-bucket"
    ManagedBy = "Terraform"
  }
}

# Enforce private access control for the main bucket
resource "aws_s3_bucket_acl" "main_acl" {
  bucket = aws_s3_bucket.main.id
  acl    = "private"
}

# Apply server-side encryption using the customer-managed KMS key
resource "aws_s3_bucket_server_side_encryption_configuration" "main_sse" {
  bucket = aws_s3_bucket.main.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    # Enforce bucket key for better performance and lower KMS costs
    bucket_key_enabled = true
  }
}

# Enable versioning on the primary bucket to protect against accidental deletions or overwrites
resource "aws_s3_bucket_versioning" "main_versioning" {
  bucket = aws_s3_bucket.main.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Block all public access to the primary bucket
resource "aws_s3_bucket_public_access_block" "main_pab" {
  bucket = aws_s3_bucket.main.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enable server access logging for the primary bucket
resource "aws_s3_bucket_logging" "main_logging" {
  bucket = aws_s3_bucket.main.id

  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "log/"
}

# Bucket policy to enforce encryption in transit by denying non-HTTPS requests
resource "aws_s3_bucket_policy" "enforce_tls" {
  bucket = aws_s3_bucket.main.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowSSLRequestsOnly"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.main.arn,
          "${aws_s3_bucket.main.arn}/*",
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
