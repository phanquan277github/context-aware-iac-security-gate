terraform {
  required_version = ">= 1.0"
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

# Standard tags for resource identification and cost allocation
locals {
  standard_tags = {
    ManagedBy = "Terraform"
    Project   = "S3-Secure-Bucket"
  }
}

# A KMS key for encrypting the S3 buckets, enforcing encryption with customer-managed keys
resource "aws_kms_key" "s3_key" {
  description             = "KMS key for encrypting the primary S3 bucket and its log bucket"
  deletion_window_in_days = 10
  enable_key_rotation     = true # Security Best Practice: Enable key rotation
  tags                    = local.standard_tags
}

# S3 bucket for storing access logs from the primary bucket
# This follows the security principle of separating logs from data
resource "aws_s3_bucket" "access_logs" {
  bucket = "my-bucket-access-logs-${random_id.this.hex}" # Bucket names must be globally unique

  tags = merge(local.standard_tags, {
    Name = "my-bucket-access-logs"
  })
}

# Enforce encryption at rest for the access logs bucket using our KMS key
resource "aws_s3_bucket_server_side_encryption_configuration" "access_logs" {
  bucket = aws_s3_bucket.access_logs.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
  }
}

# Security Control: Block all public access for the access logs bucket
resource "aws_s3_bucket_public_access_block" "access_logs" {
  bucket                  = aws_s3_bucket.access_logs.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enable versioning on the access logs bucket to prevent accidental deletion or modification
resource "aws_s3_bucket_versioning" "access_logs" {
  bucket = aws_s3_bucket.access_logs.id
  versioning_configuration {
    status = "Enabled"
  }
}

# The primary S3 bucket as requested
resource "aws_s3_bucket" "main" {
  bucket = "my-bucket-${random_id.this.hex}" # Bucket names must be globally unique; using a random suffix.

  tags = merge(local.standard_tags, {
    Name = "my-bucket"
  })
}

# Security Control: Block all public access for the primary bucket
resource "aws_s3_bucket_public_access_block" "main" {
  bucket                  = aws_s3_bucket.main.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enable versioning on the primary bucket to protect against data loss
resource "aws_s3_bucket_versioning" "main" {
  bucket = aws_s3_bucket.main.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security Control: Enforce server-side encryption at rest using the dedicated KMS key
resource "aws_s3_bucket_server_side_encryption_configuration" "main" {
  bucket = aws_s3_bucket.main.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
  }
}

# Security Control: Enable access logging for all actions performed on the bucket
resource "aws_s3_bucket_logging" "main" {
  bucket        = aws_s3_bucket.main.id
  target_bucket = aws_s3_bucket.access_logs.id
  target_prefix = "logs/"
}

# Security Control: Apply a resource-based policy to the bucket
# This policy explicitly denies access from a specific source IP address for all S3 actions
resource "aws_s3_bucket_policy" "main" {
  bucket = aws_s3_bucket.main.id
  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "DenyIPAccessPolicy"
    Statement = [
      {
        Sid       = "DenySpecificIP"
        Effect    = "Deny"
        Principal = "*" # This principal is safe to use with a 'Deny' effect
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.main.arn,
          "${aws_s3_bucket.main.arn}/*" # Applies to the bucket and all objects within it
        ]
        Condition = {
          IpAddress = {
            # IMPORTANT: Replace this with the actual IP address you want to block
            "aws:SourceIp" = "203.0.113.10/32"
          }
        }
      }
    ]
  })
}

# Used to create a unique suffix for S3 buckets to avoid naming conflicts
resource "random_id" "this" {
  byte_length = 8
}
