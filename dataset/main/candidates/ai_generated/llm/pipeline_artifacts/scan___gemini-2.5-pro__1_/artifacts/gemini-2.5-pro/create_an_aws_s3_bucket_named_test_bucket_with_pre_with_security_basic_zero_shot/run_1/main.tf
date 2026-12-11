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

  default_tags = {
    Terraform   = "true"
    Environment = "security-demo"
  }
}

locals {
  # S3 bucket names must be globally unique.
  # A random suffix is appended to the user-provided name to ensure uniqueness.
  bucket_name         = "test-bucket"
  log_bucket_name     = "test-bucket-access-logs"
  kms_key_alias_name  = "alias/s3/test-bucket-key"
  random_bucket_suffix = random_id.bucket_suffix.hex
}

resource "random_id" "bucket_suffix" {
  byte_length = 8
}

# KMS Customer-Managed Key (CMK) for S3 bucket encryption
resource "aws_kms_key" "s3_key" {
  description             = "KMS key for S3 bucket ${local.bucket_name}"
  deletion_window_in_days = 10
  enable_key_rotation     = true

  tags = {
    Name = "${local.bucket_name}-key"
  }
}

# Alias for the KMS key for easier management
resource "aws_kms_alias" "s3_key_alias" {
  name          = local.kms_key_alias_name
  target_key_id = aws_kms_key.s3_key.key_id
}

# A separate, secure bucket to store access logs
resource "aws_s3_bucket" "log_bucket" {
  bucket = "${local.log_bucket_name}-${local.random_bucket_suffix}"
}

# Prevent public access to the log bucket
resource "aws_s3_bucket_public_access_block" "log_bucket_pab" {
  bucket                  = aws_s3_bucket.log_bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Apply server-side encryption to the log bucket
resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket_sse" {
  bucket = aws_s3_bucket.log_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256" # Using SSE-S3 for log bucket is standard practice
    }
  }
}

# Enable versioning on the log bucket to preserve log history
resource "aws_s3_bucket_versioning" "log_bucket_versioning" {
  bucket = aws_s3_bucket.log_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Main S3 Bucket
resource "aws_s3_bucket" "this" {
  bucket = "${local.bucket_name}-${local.random_bucket_suffix}"
}

# Set the bucket Access Control List (ACL) to private
resource "aws_s3_bucket_acl" "this_acl" {
  bucket = aws_s3_bucket.this.id
  acl    = "private" # Enforces that only the owner has access
}

# Block all public access at the bucket level
resource "aws_s3_bucket_public_access_block" "this_pab" {
  bucket = aws_s3_bucket.this.id

  # Block new public ACLs and uploading public objects
  block_public_acls = true
  # Block new public bucket policies
  block_public_policy = true
  # Ignore public ACLs on this bucket and any objects it contains
  ignore_public_acls = true
  # Restrict access to this bucket to only AWS services and authorized users
  restrict_public_buckets = true
}

# Enable versioning as a preventive destruction measure
resource "aws_s3_bucket_versioning" "this_versioning" {
  bucket = aws_s3_bucket.this.id

  versioning_configuration {
    status = "Enabled" # Protects objects from accidental deletion or overwrites
  }
}

# Enable server-side encryption using the customer-managed KMS key
resource "aws_s3_bucket_server_side_encryption_configuration" "this_sse" {
  bucket = aws_s3_bucket.this.id

  rule {
    apply_server_side_encryption_by_default {
      # Use a customer-managed key (CMK) for enhanced security and control
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true # Reduces KMS API call costs
  }
}

# Configure access logging for the main bucket
resource "aws_s3_bucket_logging" "this_logging" {
  bucket = aws_s3_bucket.this.id

  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "logs/"
}

# Bucket policy to enforce security controls like encryption in transit (TLS)
resource "aws_s3_bucket_policy" "this_policy" {
  bucket = aws_s3_bucket.this.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "EnforceTLSTrafficOnly"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.this.arn,
          "${aws_s3_bucket.this.arn}/*",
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
