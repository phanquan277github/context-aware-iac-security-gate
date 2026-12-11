terraform {
  required_version = ">= 1.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.0"
    }
  }
}

provider "aws" {
  region = "us-east-1" # Specify your desired AWS region
}

# Use a random suffix to ensure bucket names are globally unique
resource "random_pet" "suffix" {
  length = 2
}

# KMS Key for S3 bucket encryption
resource "aws_kms_key" "s3_key" {
  description             = "KMS key for S3 bucket encryption"
  deletion_window_in_days = 10
  enable_key_rotation     = true # Security Best Practice: Enable key rotation

  tags = {
    Name        = "s3-encryption-key-${random_pet.suffix.id}"
    Environment = "Production"
  }
}

# Alias for the KMS key for easier management
resource "aws_kms_alias" "s3_key_alias" {
  name          = "alias/s3-app-key-${random_pet.suffix.id}"
  target_key_id = aws_kms_key.s3_key.id
}

# S3 bucket to store access logs
resource "aws_s3_bucket" "log_bucket" {
  bucket = "app-access-logs-${random_pet.suffix.id}"

  tags = {
    Name        = "app-access-logs-${random_pet.suffix.id}"
    Environment = "Production"
  }
}

# Secure configuration for the log bucket: Block all public access
resource "aws_s3_bucket_public_access_block" "log_bucket_pab" {
  bucket = aws_s3_bucket.log_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Secure configuration for the log bucket: Enable versioning
resource "aws_s3_bucket_versioning" "log_bucket_versioning" {
  bucket = aws_s3_bucket.log_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Secure configuration for the log bucket: Enable server-side encryption
resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket_sse" {
  bucket = aws_s3_bucket.log_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# The primary S3 bucket
resource "aws_s3_bucket" "main_bucket" {
  bucket = "secure-app-data-${random_pet.suffix.id}"

  tags = {
    Name        = "secure-app-data-${random_pet.suffix.id}"
    Environment = "Production"
  }
}

# Security Control: Enable server-side encryption using the customer-managed KMS key
resource "aws_s3_bucket_server_side_encryption_configuration" "main_bucket_sse" {
  bucket = aws_s3_bucket.main_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true # Reduces KMS costs by using a bucket-level key
  }
}

# Security Control: Block all public access to the S3 bucket
resource "aws_s3_bucket_public_access_block" "main_bucket_pab" {
  bucket = aws_s3_bucket.main_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enable object versioning for data protection and recovery
resource "aws_s3_bucket_versioning" "main_bucket_versioning" {
  bucket = aws_s3_bucket.main_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security Control: Enable S3 access logging for auditing
resource "aws_s3_bucket_logging" "main_bucket_logging" {
  bucket = aws_s3_bucket.main_bucket.id

  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "log/"
}

# Security Control: Enforce encryption in transit (TLS) for all S3 operations
data "aws_iam_policy_document" "s3_tls_policy_doc" {
  statement {
    sid       = "AllowOnlyTLSTraffic"
    effect    = "Deny"
    actions   = ["s3:*"]
    resources = [
      aws_s3_bucket.main_bucket.arn,
      "${aws_s3_bucket.main_bucket.arn}/*",
    ]
    principals {
      type        = "*"
      identifiers = ["*"]
    }
    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

resource "aws_s3_bucket_policy" "main_bucket_tls_policy" {
  bucket = aws_s3_bucket.main_bucket.id
  policy = data.aws_iam_policy_document.s3_tls_policy_doc.json
}
