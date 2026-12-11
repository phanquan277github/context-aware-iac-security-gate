terraform {
  required_version = ">= 1.0.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 4.0.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

variable "bucket_suffix" {
  description = "Suffix for bucket names"
  type        = string
  default     = "test"
}

variable "local_file_path" {
  description = "Local file path for order_data2.csv"
  type        = string
  default     = "./order_data2.csv"
}

# Random suffix for globally unique bucket names
resource "random_id" "bucket_id" {
  byte_length = 4
}

# CloudGoat data storage bucket - configured with security best practices
resource "aws_s3_bucket" "cloudgoat_data" {
  bucket = "cloudgoat-data-${var.bucket_suffix}-${random_id.bucket_id.hex}"

  tags = {
    Name        = "cloudgoat-data-bucket"
    Environment = var.bucket_suffix
    Purpose     = "CloudGoat data storage"
  }
}

# Enable versioning for CloudGoat bucket for data protection
resource "aws_s3_bucket_versioning" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Server-side encryption for CloudGoat bucket
resource "aws_s3_bucket_server_side_encryption_configuration" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

# Private ACL for CloudGoat bucket
resource "aws_s3_bucket_acl" "cloudgoat_data" {
  depends_on = [aws_s3_bucket_ownership_controls.cloudgoat_data]
  bucket     = aws_s3_bucket.cloudgoat_data.id
  acl        = "private"
}

# Ownership controls for CloudGoat bucket - ObjectWriter access
resource "aws_s3_bucket_ownership_controls" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  rule {
    object_ownership = "ObjectWriter"
  }
}

# Block all public access for CloudGoat bucket
resource "aws_s3_bucket_public_access_block" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enable access logging for CloudGoat bucket
resource "aws_s3_bucket" "cloudgoat_logs" {
  bucket = "cloudgoat-logs-${var.bucket_suffix}-${random_id.bucket_id.hex}"

  tags = {
    Name        = "cloudgoat-logs-bucket"
    Environment = var.bucket_suffix
    Purpose     = "Access logs storage"
  }
}

resource "aws_s3_bucket_ownership_controls" "cloudgoat_logs" {
  bucket = aws_s3_bucket.cloudgoat_logs.id
  rule {
    object_ownership = "BucketOwnerPreferred"
  }
}

resource "aws_s3_bucket_acl" "cloudgoat_logs" {
  depends_on = [aws_s3_bucket_ownership_controls.cloudgoat_logs]
  bucket     = aws_s3_bucket.cloudgoat_logs.id
  acl        = "log-delivery-write"
}

resource "aws_s3_bucket_public_access_block" "cloudgoat_logs" {
  bucket = aws_s3_bucket.cloudgoat_logs.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "cloudgoat_logs" {
  bucket = aws_s3_bucket.cloudgoat_logs.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_logging" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id

  target_bucket = aws_s3_bucket.cloudgoat_logs.id
  target_prefix = "cloudgoat-data-logs/"
}

# Web data storage bucket
resource "aws_s3_bucket" "web_data" {
  bucket = "web-data-${var.bucket_suffix}-${random_id.bucket_id.hex}"

  tags = {
    Name        = "web-data-bucket"
    Environment = var.bucket_suffix
    Purpose     = "Web data storage"
  }
}

# Enable versioning for web data bucket
resource "aws_s3_bucket_versioning" "web_data" {
  bucket = aws_s3_bucket.web_data.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Server-side encryption for web data bucket
resource "aws_s3_bucket_server_side_encryption_configuration" "web_data" {
  bucket = aws_s3_bucket.web_data.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

# Private ACL for web data bucket
resource "aws_s3_bucket_acl" "web_data" {
  depends_on = [aws_s3_bucket_ownership_controls.web_data]
  bucket     = aws_s3_bucket.web_data.id
  acl        = "private"
}

# Ownership controls for web data bucket - ObjectWriter access
resource "aws_s3_bucket_ownership_controls" "web_data" {
  bucket = aws_s3_bucket.web_data.id
  rule {
    object_ownership = "ObjectWriter"
  }
}

# Public access block for web data bucket as specified
# Note: block_public_policy is set to false to allow the bucket policy below
# SECURITY WARNING: The requested bucket policy allows all principals to PutObject
# This is a significant security risk - in production, restrict principals to specific accounts/roles
resource "aws_s3_bucket_public_access_block" "web_data" {
  bucket = aws_s3_bucket.web_data.id

  block_public_acls       = true
  block_public_policy     = false # Required to apply the bucket policy with wildcard principal
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enable access logging for web data bucket
resource "aws_s3_bucket_logging" "web_data" {
  bucket = aws_s3_bucket.web_data.id

  target_bucket = aws_s3_bucket.cloudgoat_logs.id
  target_prefix = "web-data-logs/"
}

# Upload order_data2.csv to web data bucket
resource "aws_s3_object" "order_data" {
  bucket = aws_s3_bucket.web_data.id
  key    = "order_data2.csv"
  source = var.local_file_path

  # Enable server-side encryption for the object
  server_side_encryption = "aws:kms"

  tags = {
    Name        = "order-data-file"
    Environment = var.bucket_suffix
  }
}

# Bucket policy allowing s3:PutObject for all principals
# SECURITY WARNING: This policy allows ANY principal to upload objects to this bucket
# This is implemented as requested but represents a significant security risk
# In production, replace "*" with specific AWS account IDs or IAM principals
data "aws_iam_policy_document" "web_data_policy" {
  statement {
    sid    = "AllowPutObjectForAllPrincipals"
    effect = "Allow"

    principals {
      type        = "*"
      identifiers = ["*"]
    }

    actions = [
      "s3:PutObject"
    ]

    resources = [
      "${aws_s3_bucket.web_data.arn}/*"
    ]

    # Adding condition to enforce encryption on uploaded objects
    condition {
      test     = "StringEquals"
      variable = "s3:x-amz-server-side-encryption"
      values   = ["aws:kms", "AES256"]
    }
  }

  # Enforce TLS for all requests
  statement {
    sid    = "EnforceTLS"
    effect = "Deny"

    principals {
      type        = "*"
      identifiers = ["*"]
    }

    actions = [
      "s3:*"
    ]

    resources = [
      aws_s3_bucket.web_data.arn,
      "${aws_s3_bucket.web_data.arn}/*"
    ]

    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

resource "aws_s3_bucket_policy" "web_data" {
  bucket = aws_s3_bucket.web_data.id
  policy = data.aws_iam_policy_document.web_data_policy.json

  depends_on = [aws_s3_bucket_public_access_block.web_data]
}

# Outputs
output "cloudgoat_bucket_id" {
  description = "CloudGoat data bucket ID"
  value       = aws_s3_bucket.cloudgoat_data.id
}

output "cloudgoat_bucket_arn" {
  description = "CloudGoat data bucket ARN"
  value       = aws_s3_bucket.cloudgoat_data.arn
}

output "web_data_bucket_id" {
  description = "Web data bucket ID"
  value       = aws_s3_bucket.web_data.id
}

output "web_data_bucket_arn" {
  description = "Web data bucket ARN"
  value       = aws_s3_bucket.web_data.arn
}
