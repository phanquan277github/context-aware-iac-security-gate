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

variable "aws_region" {
  description = "AWS region for the resources."
  type        = string
  default     = "us-east-1"
}

variable "bucket_name" {
  description = "The name of the S3 bucket. Must be globally unique."
  type        = string
  default     = "mybucket"
}

variable "kms_key_arn" {
  description = "ARN of the KMS key for S3 server-side encryption."
  type        = string
}

variable "logging_bucket_id" {
  description = "The ID of the S3 bucket where access logs will be stored."
  type        = string
}

variable "object_lock_mode" {
  description = "The object lock retention mode. Valid values are GOVERNANCE or COMPLIANCE."
  type        = string
  default     = "GOVERNANCE"
  validation {
    condition     = contains(["GOVERNANCE", "COMPLIANCE"], var.object_lock_mode)
    error_message = "The object_lock_mode must be either GOVERNANCE or COMPLIANCE."
  }
}

variable "object_lock_retention_days" {
  description = "The number of days for the default object lock retention period."
  type        = number
  default     = 30
}

# Object Lock requires bucket versioning to be enabled.
resource "aws_s3_bucket" "secure_bucket" {
  bucket = var.bucket_name

  # Security Control: Enable object lock for immutability and compliance.
  object_lock_enabled = true
}

# Security Control: Block all public access to the bucket.
resource "aws_s3_bucket_public_access_block" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enforce server-side encryption at rest using AWS KMS.
resource "aws_s3_bucket_server_side_encryption_configuration" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = var.kms_key_arn
    }
    # S3 Bucket Keys reduce KMS costs by decreasing the request traffic from S3 to KMS.
    bucket_key_enabled = true
  }
}

# Security Control: Enable versioning for data protection and to support Object Lock.
resource "aws_s3_bucket_versioning" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security Control: Enable detailed access logging for security and audit purposes.
resource "aws_s3_bucket_logging" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id

  target_bucket = var.logging_bucket_id
  target_prefix = "s3-access-logs/${var.bucket_name}/"
}

# Security Control: Configure the default object lock retention policy.
resource "aws_s3_bucket_object_lock_configuration" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id

  rule {
    default_retention {
      mode = var.object_lock_mode
      days = var.object_lock_retention_days
    }
  }
}
