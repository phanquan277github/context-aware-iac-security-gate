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

# --- Variables ---

variable "aws_region" {
  description = "AWS region for the resources."
  type        = string
  default     = "us-east-1"
}

variable "primary_bucket_name" {
  description = "Name for the primary S3 bucket (must be globally unique)."
  type        = string
}

variable "logging_bucket_name" {
  description = "Name for the S3 bucket to store access logs (must be globally unique)."
  type        = string
}

variable "common_tags" {
  description = "A map of tags to assign to the resources."
  type        = map(string)
  default     = {}
}

# --- Data Sources ---

data "aws_caller_identity" "current" {}

# --- KMS Key for S3 Encryption ---

resource "aws_kms_key" "s3_key" {
  description             = "KMS key for S3 bucket encryption"
  deletion_window_in_days = 10
  enable_key_rotation     = true # Security Best Practice: Enable key rotation

  tags = var.common_tags
}

resource "aws_kms_alias" "s3_key" {
  name          = "alias/s3-secure-key"
  target_key_id = aws_kms_key.s3_key.key_id
}

# --- Primary S3 Bucket ---

resource "aws_s3_bucket" "primary" {
  bucket = var.primary_bucket_name
  tags   = var.common_tags
}

# Control: Block all public access to the primary bucket
resource "aws_s3_bucket_public_access_block" "primary" {
  bucket = aws_s3_bucket.primary.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Control: Enforce encryption at rest using a dedicated KMS key
resource "aws_s3_bucket_server_side_encryption_configuration" "primary" {
  bucket = aws_s3_bucket.primary.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    bucket_key_enabled = true # Reduces KMS API calls and cost
  }
}

# Control: Enable versioning for data protection and recovery
resource "aws_s3_bucket_versioning" "primary" {
  bucket = aws_s3_bucket.primary.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Control: Enforce encryption in transit (TLS/HTTPS)
resource "aws_s3_bucket_policy" "primary" {
  bucket = aws_s3_bucket.primary.id

  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Sid       = "EnforceTLS",
        Effect    = "Deny",
        Principal = "*",
        Action    = "s3:*",
        Resource = [
          aws_s3_bucket.primary.arn,
          "${aws_s3_bucket.primary.arn}/*",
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


# --- Logging S3 Bucket ---

resource "aws_s3_bucket" "logging" {
  bucket = var.logging_bucket_name
  tags   = var.common_tags
}

# Control: Block all public access to the logging bucket
resource "aws_s3_bucket_public_access_block" "logging" {
  bucket = aws_s3_bucket.logging.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Control: Enforce encryption at rest for the logging bucket
resource "aws_s3_bucket_server_side_encryption_configuration" "logging" {
  bucket = aws_s3_bucket.logging.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    bucket_key_enabled = true
  }
}

# Control: Enable versioning on the logging bucket
resource "aws_s3_bucket_versioning" "logging" {
  bucket = aws_s3_bucket.logging.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Control: Manage log lifecycle to reduce storage costs
resource "aws_s3_bucket_lifecycle_configuration" "logging" {
  bucket = aws_s3_bucket.logging.id

  rule {
    id     = "log-lifecycle"
    status = "Enabled"

    # Transition logs to cheaper storage after 90 days
    transition {
      days          = 90
      storage_class = "STANDARD_IA"
    }

    # Expire logs after 365 days
    expiration {
      days = 365
    }
  }
}

# Control: Least-privilege policy to allow S3 logging service to write logs and enforce TLS
resource "aws_s3_bucket_policy" "logging" {
  bucket = aws_s3_bucket.logging.id

  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Sid    = "AllowS3LoggingService",
        Effect = "Allow",
        Principal = {
          Service = "logging.s3.amazonaws.com"
        },
        Action = "s3:PutObject",
        Resource = [
          "${aws_s3_bucket.logging.arn}/log/*"
        ],
        # Best practice: Confused deputy prevention
        Condition = {
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          },
          ArnLike = {
            "aws:SourceArn" = aws_s3_bucket.primary.arn
          }
        }
      },
      {
        Sid       = "EnforceTLS",
        Effect    = "Deny",
        Principal = "*",
        Action    = "s3:*",
        Resource = [
          aws_s3_bucket.logging.arn,
          "${aws_s3_bucket.logging.arn}/*",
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

# --- Bucket Logging Configuration ---

# Control: Enable server access logging for the primary bucket
resource "aws_s3_bucket_logging" "primary" {
  bucket = aws_s3_bucket.primary.id

  target_bucket = aws_s3_bucket.logging.id
  target_prefix = "log/" # Log object key prefix as requested
}
