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
  description = "The AWS region to deploy resources in."
  type        = string
  default     = "us-east-1"
}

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
  description = "The ID of the S3 bucket where access logs will be stored."
  type        = string
}

variable "object_lock_retention_days" {
  description = "The number of days for the default object lock retention period."
  type        = number
  default     = 30
}

variable "object_lock_mode" {
  description = "The object lock retention mode. Valid values are GOVERNANCE or COMPLIANCE."
  type        = string
  default     = "COMPLIANCE"
}

variable "common_tags" {
  description = "A map of tags to assign to the resources."
  type        = map(string)
  default = {
    Terraform = "true"
    Security  = "high"
  }
}

# --- S3 Bucket and Core Configurations ---

# Object Lock requires bucket versioning to be enabled.
# The bucket name is suffixed with the account ID to ensure global uniqueness.
data "aws_caller_identity" "current" {}

resource "aws_s3_bucket" "secure_bucket" {
  bucket = "${var.bucket_name}-${data.aws_caller_identity.current.account_id}"

  # Control: Enable Object Lock for WORM (Write Once, Read Many) compliance.
  object_lock_enabled = true

  tags = var.common_tags
}

# Control: Enable versioning for data protection and as a prerequisite for Object Lock.
resource "aws_s3_bucket_versioning" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Control: Block all public access to the bucket.
resource "aws_s3_bucket_public_access_block" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Control: Enforce server-side encryption at rest using AWS KMS.
resource "aws_s3_bucket_server_side_encryption_configuration" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = var.kms_key_arn
    }
    # S3 Bucket Keys reduce the cost of KMS requests.
    bucket_key_enabled = true
  }
}

# Control: Enable detailed server access logging for security monitoring and auditing.
resource "aws_s3_bucket_logging" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id

  target_bucket = var.logging_bucket_id
  target_prefix = "s3-access-logs/${aws_s3_bucket.secure_bucket.id}/"
}

# --- Security Policies and Object Lock ---

# Control: Enforce encryption in transit by denying any requests that do not use TLS.
resource "aws_s3_bucket_policy" "enforce_tls" {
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

# Control: Configure the default retention rules for objects placed in the bucket.
resource "aws_s3_bucket_object_lock_configuration" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id

  rule {
    default_retention {
      mode = var.object_lock_mode
      days = var.object_lock_retention_days
    }
  }

  # This resource can only be created once and cannot be destroyed.
  # Terraform must be configured to ignore changes to this resource after its creation.
  lifecycle {
    ignore_changes = [
      rule,
      object_lock_enabled,
    ]
  }
}
