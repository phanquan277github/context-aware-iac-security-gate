terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

variable "aws_region" {
  description = "The AWS region to deploy resources in."
  type        = string
  default     = "us-east-1"
}

variable "bucket_name" {
  description = "The name of the S3 bucket. Must be globally unique."
  type        = string
}

variable "logging_bucket_name" {
  description = "The name of the S3 bucket to store access logs. Must be globally unique."
  type        = string
}

variable "kms_key_alias_name" {
  description = "The alias for the KMS key used for S3 encryption."
  type        = string
  default     = "alias/s3-secure-bucket-key"
}

# KMS Key for S3 bucket encryption
resource "aws_kms_key" "s3_key" {
  description             = "KMS key for encrypting S3 bucket objects"
  deletion_window_in_days = 10
  enable_key_rotation     = true # Security Best Practice: Enable key rotation

  tags = {
    Name = "s3-encryption-key"
  }
}

# Alias for the KMS key for easier reference
resource "aws_kms_alias" "s3_key" {
  name          = var.kms_key_alias_name
  target_key_id = aws_kms_key.s3_key.key_id
}

# S3 bucket for storing access logs
resource "aws_s3_bucket" "log_bucket" {
  bucket = var.logging_bucket_name
}

# Block all public access for the logging bucket
resource "aws_s3_bucket_public_access_block" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Prevent accidental deletion of the logging bucket
resource "aws_s3_bucket_versioning" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Main S3 bucket for application data
resource "aws_s3_bucket" "secure_bucket" {
  bucket = var.bucket_name
}

# Security Control: Block all public access to the S3 bucket
resource "aws_s3_bucket_public_access_block" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enforce server-side encryption at rest using a customer-managed KMS key
resource "aws_s3_bucket_server_side_encryption_configuration" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    # S3 Bucket Keys reduce the cost of KMS requests
    bucket_key_enabled = true
  }
}

# Security Control: Enable access logging for all requests made to the bucket
resource "aws_s3_bucket_logging" "secure_bucket" {
  bucket        = aws_s3_bucket.secure_bucket.id
  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "s3-access-logs/${var.bucket_name}/"
}

# Data Integrity: Enable versioning to protect against accidental deletion or modification
resource "aws_s3_bucket_versioning" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security Control: Enforce encryption in transit by denying non-HTTPS requests
resource "aws_s3_bucket_policy" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id

  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Sid       = "AllowSSLRequestsOnly",
        Effect    = "Deny",
        Principal = "*",
        Action    = "s3:*",
        Resource = [
          aws_s3_bucket.secure_bucket.arn,
          "${aws_s3_bucket.secure_bucket.arn}/*",
        ],
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
      }
    ]
  })
}
