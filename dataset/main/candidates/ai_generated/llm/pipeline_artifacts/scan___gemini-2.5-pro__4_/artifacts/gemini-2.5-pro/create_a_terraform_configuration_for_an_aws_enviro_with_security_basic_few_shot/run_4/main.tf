terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

# Use variables for environment-specific values
variable "aws_region" {
  description = "The AWS region to deploy resources in."
  type        = string
  default     = "us-east-1"
}

variable "kms_key_description" {
  description = "The description for the KMS key."
  type        = string
  default     = "KMS key for S3 bucket server-side encryption"
}

variable "kms_key_deletion_window" {
  description = "The waiting period in days before deleting the KMS key."
  type        = number
  default     = 10
}

variable "bucket_name" {
  description = "The name of the S3 bucket."
  type        = string
}

variable "logging_bucket_id" {
  description = "The ID of the S3 bucket to use for access logging."
  type        = string
}

# KMS key for encrypting S3 objects
resource "aws_kms_key" "s3_key" {
  description             = var.kms_key_description
  deletion_window_in_days = var.kms_key_deletion_window

  # Security Control: Enable automatic key rotation
  enable_key_rotation = true

  tags = {
    Name = "s3-encryption-key"
  }
}

# S3 bucket to store data
resource "aws_s3_bucket" "secure_data" {
  bucket = var.bucket_name
}

# Security Control: Block all public access to the S3 bucket
resource "aws_s3_bucket_public_access_block" "secure_data" {
  bucket = aws_s3_bucket.secure_data.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enable server-side encryption at rest using the customer-managed KMS key
resource "aws_s3_bucket_server_side_encryption_configuration" "secure_data" {
  bucket = aws_s3_bucket.secure_data.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    # Enable S3 Bucket Key to reduce KMS request costs
    bucket_key_enabled = true
  }
}

# Security Control: Enable S3 access logging
resource "aws_s3_bucket_logging" "secure_data" {
  bucket = aws_s3_bucket.secure_data.id

  target_bucket = var.logging_bucket_id
  target_prefix = "s3-logs/${var.bucket_name}/"
}

# Security Control: Enable versioning for object recovery and to prevent accidental deletion
resource "aws_s3_bucket_versioning" "secure_data" {
  bucket = aws_s3_bucket.secure_data.id
  versioning_configuration {
    status = "Enabled"
  }
}
