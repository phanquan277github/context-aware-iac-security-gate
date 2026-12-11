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

variable "logging_bucket_name" {
  description = "The name of the S3 bucket to store access logs."
  type        = string
  default     = "my-secure-s3-access-logs-bucket"
}

variable "kms_key_alias" {
  description = "Alias for the KMS key used for S3 encryption."
  type        = string
  default     = "alias/s3-secure-bucket-key"
}

# --- KMS Key for S3 Encryption ---
resource "aws_kms_key" "s3_key" {
  description             = "KMS key for encrypting S3 buckets"
  deletion_window_in_days = 10
  enable_key_rotation     = true # Security Best Practice: Enable key rotation
}

resource "aws_kms_alias" "s3_key_alias" {
  name          = var.kms_key_alias
  target_key_id = aws_kms_key.s3_key.key_id
}

# --- S3 Bucket for Storing Access Logs ---
resource "aws_s3_bucket" "logging_bucket" {
  bucket = var.logging_bucket_name
}

# Control: Block all public access for the logging bucket
resource "aws_s3_bucket_public_access_block" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Control: Enable server-side encryption for the logging bucket
resource "aws_s3_bucket_server_side_encryption_configuration" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    bucket_key_enabled = true
  }
}

# Control: Enable versioning for the logging bucket for data protection
resource "aws_s3_bucket_versioning" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# --- Main S3 Bucket ---
resource "aws_s3_bucket" "mybucket" {
  bucket = "mybucket"
}

# Control: Set object ownership to BucketOwnerPreferred as requested
resource "aws_s3_bucket_ownership_controls" "mybucket" {
  bucket = aws_s3_bucket.mybucket.id
  rule {
    object_ownership = "BucketOwnerPreferred"
  }
}

# Control: Set a private ACL, depending on ownership controls as requested
resource "aws_s3_bucket_acl" "mybucket" {
  depends_on = [aws_s3_bucket_ownership_controls.mybucket]
  bucket     = aws_s3_bucket.mybucket.id
  acl        = "private"
}

# Control: Block all public access
resource "aws_s3_bucket_public_access_block" "mybucket" {
  bucket = aws_s3_bucket.mybucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Control: Enable server-side encryption at rest using KMS
resource "aws_s3_bucket_server_side_encryption_configuration" "mybucket" {
  bucket = aws_s3_bucket.mybucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    bucket_key_enabled = true # Reduces KMS costs by using a bucket-level key
  }
}

# Control: Enable server access logging
resource "aws_s3_bucket_logging" "mybucket" {
  bucket = aws_s3_bucket.mybucket.id

  target_bucket = aws_s3_bucket.logging_bucket.id
  target_prefix = "s3-access-logs/mybucket/"
}

# Control: Enable versioning for data protection and recovery
resource "aws_s3_bucket_versioning" "mybucket" {
  bucket = aws_s3_bucket.mybucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Control: Enforce encryption in transit by denying non-HTTPS requests
resource "aws_s3_bucket_policy" "mybucket" {
  bucket = aws_s3_bucket.mybucket.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowSSLRequestsOnly"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.mybucket.arn,
          "${aws_s3_bucket.mybucket.arn}/*",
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
