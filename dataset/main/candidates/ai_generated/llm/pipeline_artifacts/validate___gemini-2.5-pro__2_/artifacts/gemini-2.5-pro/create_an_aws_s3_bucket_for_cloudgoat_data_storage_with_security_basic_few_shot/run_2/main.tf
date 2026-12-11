terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.5"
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

variable "bucket_suffix" {
  description = "A suffix to append to bucket names."
  type        = string
  default     = "test"
}

variable "tags" {
  description = "A map of tags to apply to all resources."
  type        = map(string)
  default = {
    Environment = "security-demo"
    ManagedBy   = "Terraform"
  }
}

# Generate a random string to ensure S3 bucket names are globally unique
resource "random_string" "unique_id" {
  length  = 8
  special = false
  upper   = false
}

# KMS Key for encrypting all S3 buckets
resource "aws_kms_key" "s3_key" {
  description             = "KMS key for S3 bucket server-side encryption"
  deletion_window_in_days = 10
  enable_key_rotation     = true # Security Best Practice: Enable key rotation
  tags                    = var.tags
}

# --- S3 Bucket for Access Logging ---
# A dedicated, secure bucket to store access logs from other buckets.
resource "aws_s3_bucket" "logging_bucket" {
  bucket = "s3-access-logs-${random_string.unique_id.result}-${var.bucket_suffix}"
  tags   = var.tags
}

# Block all public access for the logging bucket
resource "aws_s3_bucket_public_access_block" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enforce encryption at rest using KMS for the logging bucket
resource "aws_s3_bucket_server_side_encryption_configuration" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    bucket_key_enabled = true
  }
}

# Enable versioning for the logging bucket to prevent accidental deletion/overwrite
resource "aws_s3_bucket_versioning" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Enforce ObjectWriter ownership for logs written to this bucket
resource "aws_s3_bucket_ownership_controls" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# --- S3 Bucket for CloudGoat Data Storage ---
resource "aws_s3_bucket" "cloudgoat_data_storage" {
  bucket = "cloudgoat-data-${random_string.unique_id.result}-${var.bucket_suffix}"
  tags   = var.tags
}

# Set ACL to private as requested
resource "aws_s3_bucket_acl" "cloudgoat_data_storage" {
  bucket = aws_s3_bucket.cloudgoat_data_storage.id
  acl    = "private"
}

# Set object ownership controls as requested
resource "aws_s3_bucket_ownership_controls" "cloudgoat_data_storage" {
  bucket = aws_s3_bucket.cloudgoat_data_storage.id
  rule {
    object_ownership = "ObjectWriter"
  }
}

# Block all public access as a security best practice
resource "aws_s3_bucket_public_access_block" "cloudgoat_data_storage" {
  bucket = aws_s3_bucket.cloudgoat_data_storage.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enforce encryption at rest using KMS
resource "aws_s3_bucket_server_side_encryption_configuration" "cloudgoat_data_storage" {
  bucket = aws_s3_bucket.cloudgoat_data_storage.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    bucket_key_enabled = true
  }
}

# Enable versioning to protect against accidental data loss
resource "aws_s3_bucket_versioning" "cloudgoat_data_storage" {
  bucket = aws_s3_bucket.cloudgoat_data_storage.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Enable access logging for audit and security monitoring
resource "aws_s3_bucket_logging" "cloudgoat_data_storage" {
  bucket = aws_s3_bucket.cloudgoat_data_storage.id

  target_bucket = aws_s3_bucket.logging_bucket.id
  target_prefix = "logs/${aws_s3_bucket.cloudgoat_data_storage.bucket}/"
}

# --- S3 Bucket for Web Data Storage ---
resource "aws_s3_bucket" "web_data_storage" {
  bucket = "web-data-${random_string.unique_id.result}-${var.bucket_suffix}"
  tags   = var.tags
}

# Block public access as requested and per security best practices
resource "aws_s3_bucket_public_access_block" "web_data_storage" {
  bucket = aws_s3_bucket.web_data_storage.id

  block_public_acls       = true
  block_public_policy     = true # Added to prevent insecure public policies
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enforce encryption at rest using KMS
resource "aws_s3_bucket_server_side_encryption_configuration" "web_data_storage" {
  bucket = aws_s3_bucket.web_data_storage.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    bucket_key_enabled = true
  }
}

# Enable versioning to protect against accidental data loss
resource "aws_s3_bucket_versioning" "web_data_storage" {
  bucket = aws_s3_bucket.web_data_storage.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Enable access logging for audit and security monitoring
resource "aws_s3_bucket_logging" "web_data_storage" {
  bucket = aws_s3_bucket.web_data_storage.id

  target_bucket = aws_s3_bucket.logging_bucket.id
  target_prefix = "logs/${aws_s3_bucket.web_data_storage.bucket}/"
}

# Enforce bucket ownership to simplify access management
resource "aws_s3_bucket_ownership_controls" "web_data_storage" {
  bucket = aws_s3_bucket.web_data_storage.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# Local file for upload demonstration
resource "local_file" "order_data" {
  content  = "order_id,customer_id,item,quantity,price\n1001,C847,Laptop,1,1200.00\n1002,C391,Mouse,2,25.50"
  filename = "${path.module}/order_data2.csv"
}

# Upload object to the web data bucket
resource "aws_s3_object" "order_data_upload" {
  bucket = aws_s3_bucket.web_data_storage.id
  key    = "data/order_data2.csv"
  source = local_file.order_data.filename
  # Content MD5 is automatically calculated by the provider
  etag = filemd5(local_file.order_data.filename)
  # SSE is inherited from the bucket's default encryption configuration
}
