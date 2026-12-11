provider "aws" {
  region = "us-east-1"
}

variable "bucket_name" {
  description = "The name of the S3 bucket. Must be globally unique."
  type        = string
  default     = "mybucket"
}

variable "kms_key_arn" {
  description = "The ARN of the KMS key for S3 bucket server-side encryption."
  type        = string
}

variable "logging_bucket_id" {
  description = "The ID of the S3 bucket where access logs will be stored."
  type        = string
}

variable "object_lock_retention_days" {
  description = "The number of days for the default object lock retention period."
  type        = number
  default     = 365
}

# Security Control: Create a secure S3 bucket with Object Lock enabled.
# This setting is permanent after creation and requires bucket versioning.
resource "aws_s3_bucket" "secure_bucket_with_lock" {
  bucket = var.bucket_name

  # Note: Enabling object_lock_for_bucket automatically enables versioning.
  # However, it is best practice to declare the aws_s3_bucket_versioning resource explicitly.
  object_lock_enabled = true
}

# Security Control: Enable versioning for data protection and to meet Object Lock prerequisites.
resource "aws_s3_bucket_versioning" "secure_bucket_with_lock" {
  bucket = aws_s3_bucket.secure_bucket_with_lock.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security Control (User Requirement): Configure default Object Lock settings for immutability.
# COMPLIANCE mode ensures objects cannot be overwritten or deleted by any user, including the root account.
resource "aws_s3_bucket_object_lock_configuration" "secure_bucket_with_lock" {
  bucket = aws_s3_bucket.secure_bucket_with_lock.id

  rule {
    default_retention {
      mode = "COMPLIANCE"
      days = var.object_lock_retention_days
    }
  }
}

# Security Control: Block all public access to the bucket at the account and bucket level.
resource "aws_s3_bucket_public_access_block" "secure_bucket_with_lock" {
  bucket = aws_s3_bucket.secure_bucket_with_lock.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enforce server-side encryption at rest using AWS KMS.
# Bucket keys are enabled to reduce KMS API calls, lower costs, and improve performance.
resource "aws_s3_bucket_server_side_encryption_configuration" "secure_bucket_with_lock" {
  bucket = aws_s3_bucket.secure_bucket_with_lock.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = var.kms_key_arn
    }
    bucket_key_enabled = true
  }
}

# Security Control: Enable detailed server access logging for audit and security analysis.
# Logs should be sent to a separate, dedicated logging bucket.
resource "aws_s3_bucket_logging" "secure_bucket_with_lock" {
  bucket        = aws_s3_bucket.secure_bucket_with_lock.id
  target_bucket = var.logging_bucket_id
  target_prefix = "s3-access-logs/${var.bucket_name}/"
}

# Security Control: Enforce encryption in transit by denying non-HTTPS requests via a bucket policy.
resource "aws_s3_bucket_policy" "secure_bucket_with_lock" {
  bucket = aws_s3_bucket.secure_bucket_with_lock.id
  policy = jsonencode({
    "Version" : "2012-10-17",
    "Statement" : [
      {
        "Sid" : "DenyInsecureTransport",
        "Effect" : "Deny",
        "Principal" : "*",
        "Action" : "s3:*",
        "Resource" : [
          aws_s3_bucket.secure_bucket_with_lock.arn,
          "${aws_s3_bucket.secure_bucket_with_lock.arn}/*"
        ],
        "Condition" : {
          "Bool" : {
            "aws:SecureTransport" : "false"
          }
        }
      }
    ]
  })
}
