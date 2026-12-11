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
  region = "us-east-1" # Specify your desired AWS region
}

# Use a random suffix to ensure globally unique S3 bucket names
resource "random_pet" "suffix" {
  length = 2
}

# Security Control: Customer-managed KMS key for S3 bucket encryption.
# Enables key rotation and sets a deletion window to prevent accidental data loss.
resource "aws_kms_key" "s3_key" {
  description             = "KMS key for encrypting the primary S3 bucket"
  deletion_window_in_days = 10
  enable_key_rotation     = true

  tags = {
    Name        = "s3-primary-bucket-key"
    Environment = "production"
    ManagedBy   = "Terraform"
  }
}

# Security Control: S3 bucket for storing access logs from the primary bucket.
# This bucket is also encrypted and has public access blocked.
resource "aws_s3_bucket" "log_bucket" {
  bucket = "app-access-logs-${random_pet.suffix.id}"

  tags = {
    Name        = "s3-access-log-bucket"
    Environment = "production"
    ManagedBy   = "Terraform"
  }
}

# Security Control: Enforce server-side encryption for the log bucket.
resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket_encryption" {
  bucket = aws_s3_bucket.log_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Security Control: Block all public access to the log bucket.
resource "aws_s3_bucket_public_access_block" "log_bucket_pab" {
  bucket = aws_s3_bucket.log_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Primary S3 bucket for application data.
resource "aws_s3_bucket" "primary_bucket" {
  bucket = "secure-primary-data-${random_pet.suffix.id}"

  tags = {
    Name        = "s3-primary-data-bucket"
    Environment = "production"
    ManagedBy   = "Terraform"
  }
}

# Security Control: Enforce server-side encryption using the customer-managed KMS key.
resource "aws_s3_bucket_server_side_encryption_configuration" "primary_bucket_encryption" {
  bucket = aws_s3_bucket.primary_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true # S3 Bucket Key reduces KMS API calls and cost
  }
}

# Security Control: Block all public access to the primary bucket.
# This is a critical security measure to prevent accidental data exposure.
resource "aws_s3_bucket_public_access_block" "primary_bucket_pab" {
  bucket = aws_s3_bucket.primary_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enable versioning to protect against accidental deletion or modification.
resource "aws_s3_bucket_versioning" "primary_bucket_versioning" {
  bucket = aws_s3_bucket.primary_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security Control: Enable server access logging for auditing and security analysis.
resource "aws_s3_bucket_logging" "primary_bucket_logging" {
  bucket = aws_s3_bucket.primary_bucket.id

  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "logs/"
}
