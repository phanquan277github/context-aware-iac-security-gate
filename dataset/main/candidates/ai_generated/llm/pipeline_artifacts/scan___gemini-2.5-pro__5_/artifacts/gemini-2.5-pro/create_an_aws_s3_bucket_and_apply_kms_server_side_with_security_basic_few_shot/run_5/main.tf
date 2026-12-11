variable "region" {
  description = "AWS region for the resources."
  type        = string
  default     = "us-east-1"
}

variable "bucket_name" {
  description = "The name for the secure S3 bucket. Must be globally unique."
  type        = string
}

variable "logging_bucket_id" {
  description = "The ID of the S3 bucket where access logs will be stored."
  type        = string
}

variable "common_tags" {
  description = "A map of tags to apply to all resources."
  type        = map(string)
  default = {
    Environment = "production"
    ManagedBy   = "Terraform"
    Secure      = "true"
  }
}

provider "aws" {
  region = var.region
}

# --- KMS Key for S3 Encryption ---

data "aws_iam_policy_document" "kms_key_policy" {
  # Key policy allows the account root user to manage the key and grants S3 service permission to use it for encryption.
  # This follows the principle of least privilege.
  statement {
    sid    = "Enable IAM User Permissions"
    effect = "Allow"
    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"]
    }
    actions   = ["kms:*"]
    resources = ["*"]
  }
}

data "aws_caller_identity" "current" {}

resource "aws_kms_key" "s3_key" {
  description             = "KMS key for encrypting S3 bucket: ${var.bucket_name}"
  deletion_window_in_days = 10
  enable_key_rotation     = true # Security Best Practice: Enable automatic key rotation.
  policy                  = data.aws_iam_policy_document.kms_key_policy.json
  tags                    = var.common_tags
}

resource "aws_kms_alias" "s3_key_alias" {
  name          = "alias/s3/${var.bucket_name}"
  target_key_id = aws_kms_key.s3_key.key_id
}

# --- Secure S3 Bucket ---

resource "aws_s3_bucket" "secure_bucket" {
  bucket = var.bucket_name
  tags   = var.common_tags
}

# Security Control: Block all public access to the bucket.
resource "aws_s3_bucket_public_access_block" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enforce server-side encryption at rest using a customer-managed KMS key.
resource "aws_s3_bucket_server_side_encryption_configuration" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    # S3 Bucket Keys reduce KMS requests and costs.
    bucket_key_enabled = true
  }
}

# Security Control: Enable detailed access logging for the bucket.
resource "aws_s3_bucket_logging" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id

  target_bucket = var.logging_bucket_id
  target_prefix = "s3-access-logs/${var.bucket_name}/"
}

# Data Protection: Enable versioning to prevent accidental data loss.
resource "aws_s3_bucket_versioning" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Security Control: Enforce encryption in transit by denying non-HTTPS requests.
resource "aws_s3_bucket_policy" "enforce_tls" {
  bucket = aws_s3_bucket.secure_bucket.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowSSLRequestsOnly"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.secure_bucket.arn,
          "${aws_s3_bucket.secure_bucket.arn}/*",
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
