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

# --- Variables ---

variable "bucket_name" {
  description = "The name of the S3 bucket."
  type        = string
  default     = "mybucket"
}

variable "kms_key_arn" {
  description = "ARN of the KMS key for S3 server-side encryption."
  type        = string
}

variable "logging_bucket_id" {
  description = "The ID of the S3 bucket used for access logging."
  type        = string
}

variable "object_lock_retention_days" {
  description = "The number of days to retain objects under the default retention policy."
  type        = number
  default     = 30
}

variable "object_lock_mode" {
  description = "The object lock retention mode. Valid values are GOVERNANCE or COMPLIANCE."
  type        = string
  default     = "COMPLIANCE"
}

variable "aws_region" {
  description = "AWS region for the resources."
  type        = string
  default     = "us-east-1"
}

variable "common_tags" {
  description = "A map of tags to assign to the resources."
  type        = map(string)
  default = {
    Environment = "production"
    ManagedBy   = "Terraform"
  }
}

# --- S3 Bucket and Security Configurations ---

resource "aws_s3_bucket" "secure_bucket" {
  bucket = var.bucket_name

  # Security: Enable object lock for WORM (Write Once, Read Many) compliance.
  object_lock_enabled = true

  tags = var.common_tags
}

# Security: Versioning is required for Object Lock and provides protection against accidental deletion.
resource "aws_s3_bucket_versioning" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security: Explicitly block all public access to the bucket.
resource "aws_s3_bucket_public_access_block" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security: Enforce encryption at rest using a customer-managed KMS key.
resource "aws_s3_bucket_server_side_encryption_configuration" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = var.kms_key_arn
    }
    # Security: Bucket keys reduce KMS API calls and costs.
    bucket_key_enabled = true
  }
}

# Security: Enable server access logging for audit and security monitoring.
resource "aws_s3_bucket_logging" "secure_bucket" {
  bucket        = aws_s3_bucket.secure_bucket.id
  target_bucket = var.logging_bucket_id
  target_prefix = "s3-access-logs/${var.bucket_name}/"
}

# Security: Configure the default object lock rule for compliance.
resource "aws_s3_bucket_object_lock_configuration" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id

  rule {
    default_retention {
      mode = var.object_lock_mode
      days = var.object_lock_retention_days
    }
  }

  # Versioning must be enabled on the bucket.
  depends_on = [aws_s3_bucket_versioning.secure_bucket]
}
