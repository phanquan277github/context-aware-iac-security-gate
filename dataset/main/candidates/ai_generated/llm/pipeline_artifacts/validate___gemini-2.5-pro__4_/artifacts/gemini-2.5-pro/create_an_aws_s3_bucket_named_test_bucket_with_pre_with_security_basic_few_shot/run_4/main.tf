variable "bucket_name" {
  description = "The name of the S3 bucket. Must be globally unique."
  type        = string
  default     = "test-bucket-for-secure-infra"
}

variable "logging_bucket_id" {
  description = "The ID of the S3 bucket where access logs will be stored."
  type        = string
}

variable "region" {
  description = "AWS region for the resources."
  type        = string
  default     = "us-east-1"
}

provider "aws" {
  region = var.region
}

# --- S3 Bucket for storing data ---

resource "aws_s3_bucket" "main" {
  bucket = var.bucket_name
  acl    = "private" # Restrict access to the bucket owner

  # Terraform-level protection against accidental destruction
  lifecycle {
    prevent_destroy = true
  }

  tags = {
    Name        = var.bucket_name
    Environment = "production"
  }
}

# Block all public access to the S3 bucket
resource "aws_s3_bucket_public_access_block" "main" {
  bucket = aws_s3_bucket.main.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enable versioning to prevent accidental data deletion or overwrites
resource "aws_s3_bucket_versioning" "main" {
  bucket = aws_s3_bucket.main.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Enforce server-side encryption at rest for all objects in the bucket
resource "aws_s3_bucket_server_side_encryption_configuration" "main" {
  bucket = aws_s3_bucket.main.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Enable access logging for security and audit purposes
resource "aws_s3_bucket_logging" "main" {
  bucket        = aws_s3_bucket.main.id
  target_bucket = var.logging_bucket_id
  target_prefix = "s3-access-logs/${var.bucket_name}/"
}
