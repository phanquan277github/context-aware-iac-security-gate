terraform {
  required_version = ">= 1.3.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1" # Specify your desired AWS region
}

data "aws_caller_identity" "current" {}

# Security: A customer-managed KMS key for S3 bucket encryption.
resource "aws_kms_key" "s3_key" {
  description             = "KMS key for secure S3 bucket encryption"
  deletion_window_in_days = 10
  enable_key_rotation     = true

  tags = {
    Name        = "s3-application-key"
    CreatedBy   = "Terraform"
    Environment = "production"
  }
}

# A separate, secure S3 bucket to store access logs.
resource "aws_s3_bucket" "log_bucket" {
  # Bucket names must be globally unique. Change this to a unique name.
  bucket = "my-secure-app-s3-access-logs-bucket-12345"

  tags = {
    Name        = "s3-access-logs-bucket"
    CreatedBy   = "Terraform"
    Environment = "production"
  }
}

# Security: Enable server-side encryption for the log bucket.
resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      # SSE-S3 (AES256) is sufficient and recommended for S3 access log buckets.
      sse_algorithm = "AES256"
    }
  }
}

# Security: Enable versioning for the log bucket.
resource "aws_s3_bucket_versioning" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Security: Block all public access for the log bucket.
resource "aws_s3_bucket_public_access_block" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# The primary S3 bucket for application data.
resource "aws_s3_bucket" "main_bucket" {
  # Bucket names must be globally unique. Change this to a unique name.
  bucket = "my-secure-application-data-bucket-12345"

  tags = {
    Name        = "my-secure-app-bucket"
    CreatedBy   = "Terraform"
    Environment = "production"
  }
}

# Security: Explicitly block all public access to the bucket.
# This resource enforces the 'No Public Exposure' policy.
resource "aws_s3_bucket_public_access_block" "main_bucket" {
  bucket = aws_s3_bucket.main_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security: Enable server-side encryption using the customer-managed KMS key.
resource "aws_s3_bucket_server_side_encryption_configuration" "main_bucket" {
  bucket = aws_s3_bucket.main_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    # S3 Bucket Key reduces KMS API calls and costs.
    bucket_key_enabled = true
  }
}

# Security & Data Integrity: Enable versioning to protect against accidental deletion/overwrite.
resource "aws_s3_bucket_versioning" "main_bucket" {
  bucket = aws_s3_bucket.main_bucket.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Security: Enable detailed access logging for audit and monitoring.
resource "aws_s3_bucket_logging" "main_bucket" {
  bucket = aws_s3_bucket.main_bucket.id

  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "logs/"
}

# Data Management: Define lifecycle policies for cost optimization and retention.
resource "aws_s3_bucket_lifecycle_configuration" "main_bucket" {
  bucket = aws_s3_bucket.main_bucket.id

  rule {
    id     = "expire-noncurrent-versions"
    status = "Enabled"

    # Expire non-current versions after 90 days to save costs.
    noncurrent_version_expiration {
      noncurrent_days = 90
    }
  }
}

# Security: Least-privilege policy allowing the S3 logging service to write to the log bucket.
data "aws_iam_policy_document" "allow_s3_logging" {
  statement {
    sid    = "S3ServerAccessLogsPolicy"
    effect = "Allow"
    principals {
      type        = "Service"
      identifiers = ["logging.s3.amazonaws.com"]
    }
    actions   = ["s3:PutObject"]
    resources = ["${aws_s3_bucket.log_bucket.arn}/*"]

    # Condition to ensure logs only come from our specified source bucket.
    condition {
      test     = "ArnLike"
      variable = "aws:SourceArn"
      values   = [aws_s3_bucket.main_bucket.arn]
    }
    # Condition to ensure logs only come from our account.
    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }
}

resource "aws_s3_bucket_policy" "allow_s3_logging" {
  bucket = aws_s3_bucket.log_bucket.id
  policy = data.aws_iam_policy_document.allow_s3_logging.json
}
