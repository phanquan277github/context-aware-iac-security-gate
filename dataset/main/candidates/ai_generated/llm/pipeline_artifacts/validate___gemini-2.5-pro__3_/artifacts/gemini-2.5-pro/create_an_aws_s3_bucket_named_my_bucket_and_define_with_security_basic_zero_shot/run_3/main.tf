terraform {
  required_version = ">= 1.3.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.5"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

# Use a random suffix to ensure the S3 bucket names are globally unique.
resource "random_id" "suffix" {
  byte_length = 8
}

locals {
  # Centralized and consistent tagging for all resources.
  common_tags = {
    Terraform   = "true"
    Environment = "production"
    ManagedBy   = "Terraform"
  }
  bucket_name      = "my-bucket-${random_id.suffix.hex}"
  log_bucket_name  = "my-bucket-logs-${random_id.suffix.hex}"
  denied_ip_source = "192.0.2.1/32" # Placeholder IP address to deny.
}

# Security Control: Create a customer-managed KMS key for S3 bucket encryption.
resource "aws_kms_key" "s3_key" {
  description             = "KMS key for S3 bucket server-side encryption"
  deletion_window_in_days = 10
  enable_key_rotation     = true

  tags = local.common_tags
}

# Security Control: S3 bucket for storing access logs, also configured securely.
resource "aws_s3_bucket" "logging_bucket" {
  bucket = local.log_bucket_name

  tags = local.common_tags
}

# Security Control: Prevent any public access to the logging bucket.
resource "aws_s3_bucket_public_access_block" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enable versioning on the logging bucket.
resource "aws_s3_bucket_versioning" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security Control: Apply server-side encryption to the logging bucket.
resource "aws_s3_bucket_server_side_encryption_configuration" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Security Control: Apply a lifecycle rule to the logging bucket to manage log file retention.
resource "aws_s3_bucket_lifecycle_configuration" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id

  rule {
    id     = "log-retention"
    status = "Enabled"

    expiration {
      days = 90
    }
  }
}

# Security Control: Grant S3 logging service principal write permissions to the logging bucket.
resource "aws_s3_bucket_policy" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id
  policy = data.aws_iam_policy_document.logging_bucket.json
}

data "aws_iam_policy_document" "logging_bucket" {
  statement {
    principals {
      type        = "Service"
      identifiers = ["logging.s3.amazonaws.com"]
    }
    actions = [
      "s3:PutObject",
    ]
    resources = [
      "${aws_s3_bucket.logging_bucket.arn}/*",
    ]
    condition {
      test     = "ArnLike"
      variable = "aws:SourceArn"
      values   = [aws_s3_bucket.main.arn]
    }
    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }
}

data "aws_caller_identity" "current" {}

# The primary S3 bucket requested by the user.
resource "aws_s3_bucket" "main" {
  # Note: The requested name 'my_bucket' is not DNS compliant. Hyphens are used instead.
  # The bucket name is made unique by appending a random suffix.
  bucket = local.bucket_name

  tags = local.common_tags
}

# Security Control: Block all public access configurations for the S3 bucket.
resource "aws_s3_bucket_public_access_block" "main" {
  bucket = aws_s3_bucket.main.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enable versioning to protect against accidental deletion or modification.
resource "aws_s3_bucket_versioning" "main" {
  bucket = aws_s3_bucket.main.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security Control: Configure server-side encryption at rest using the customer-managed KMS key.
resource "aws_s3_bucket_server_side_encryption_configuration" "main" {
  bucket = aws_s3_bucket.main.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

# Security Control: Enable access logging for all requests made to the bucket.
resource "aws_s3_bucket_logging" "main" {
  bucket = aws_s3_bucket.main.id

  target_bucket = aws_s3_bucket.logging_bucket.id
  target_prefix = "log/"
}

# Security Control: Bucket policy to explicitly deny actions from a specific IP address.
resource "aws_s3_bucket_policy" "main" {
  bucket = aws_s3_bucket.main.id

  # Using jsonencode as requested to construct the policy.
  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "DenyAccessFromSpecificIP"
    Statement = [
      {
        Sid       = "IPDeny"
        Effect    = "Deny"
        Principal = "*" # This is safe because the effect is "Deny".
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.main.arn,
          "${aws_s3_bucket.main.arn}/*",
        ]
        Condition = {
          IpAddress = {
            "aws:SourceIp" = local.denied_ip_source
          }
        }
      },
    ]
  })
}
