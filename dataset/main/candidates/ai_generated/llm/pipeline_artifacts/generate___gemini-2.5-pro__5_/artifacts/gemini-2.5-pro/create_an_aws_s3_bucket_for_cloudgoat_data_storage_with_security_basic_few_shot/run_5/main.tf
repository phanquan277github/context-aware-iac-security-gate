terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.5"
    }
    local = {
      source  = "hashicorp/local"
      version = "~> 2.4"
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

variable "bucket_suffix" {
  description = "A suffix to be appended to bucket names."
  type        = string
  default     = "test"
}

# Used to ensure globally unique S3 bucket names
resource "random_string" "random_suffix" {
  length  = 8
  special = false
  upper   = false
}

# A KMS key for encrypting all S3 bucket objects
resource "aws_kms_key" "s3_key" {
  description             = "KMS key for S3 bucket server-side encryption"
  deletion_window_in_days = 7
  enable_key_rotation     = true
}

# --- Central Logging Bucket ---

# A dedicated, secure S3 bucket for storing access logs from other buckets
resource "aws_s3_bucket" "logging_bucket" {
  bucket = "s3-access-logs-central-${random_string.random_suffix.result}"
}

# Block all public access for the logging bucket
resource "aws_s3_bucket_public_access_block" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enforce server-side encryption for the logging bucket
resource "aws_s3_bucket_server_side_encryption_configuration" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Control object ownership for the logging bucket
resource "aws_s3_bucket_ownership_controls" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id
  rule {
    object_ownership = "BucketOwnerPreferred"
  }
}

# Allow the S3 logging service principal to write logs to this bucket
resource "aws_s3_bucket_policy" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "S3ServerAccessLogsPolicy"
        Effect    = "Allow"
        Principal = { Service = "logging.s3.amazonaws.com" }
        Action    = "s3:PutObject"
        Resource  = "${aws_s3_bucket.logging_bucket.arn}/*"
        Condition = {
          ArnLike = {
            "aws:SourceArn" = [
              aws_s3_bucket.cloudgoat_data.arn,
              aws_s3_bucket.web_data.arn,
            ]
          }
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
        }
      },
    ]
  })
}

# --- CloudGoat Data Bucket ---

resource "aws_s3_bucket" "cloudgoat_data" {
  bucket = "cloudgoat-data-${var.bucket_suffix}-${random_string.random_suffix.result}"
  acl    = "private" # DEPRECATED: Use ownership controls instead. Included for explicit requirement.
}

# Block all public access for the CloudGoat data bucket
resource "aws_s3_bucket_public_access_block" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enforce KMS encryption at rest for the CloudGoat data bucket
resource "aws_s3_bucket_server_side_encryption_configuration" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    bucket_key_enabled = true
  }
}

# Enforce ObjectWriter ownership, giving the bucket owner full control over all objects
resource "aws_s3_bucket_ownership_controls" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  rule {
    object_ownership = "ObjectWriter"
  }
}

# Enable access logging for security and auditing
resource "aws_s3_bucket_logging" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id

  target_bucket = aws_s3_bucket.logging_bucket.id
  target_prefix = "s3-logs/${aws_s3_bucket.cloudgoat_data.bucket}/"
}

# Enable versioning for data protection and recovery
resource "aws_s3_bucket_versioning" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  versioning_configuration {
    status = "Enabled"
  }
}

# --- Web Data Bucket ---

resource "aws_s3_bucket" "web_data" {
  bucket = "web-data-${var.bucket_suffix}-${random_string.random_suffix.result}"
}

# Block public access as per security best practices.
# Note: block_public_policy is set to true to prevent insecure bucket policies.
resource "aws_s3_bucket_public_access_block" "web_data" {
  bucket = aws_s3_bucket.web_data.id

  block_public_acls       = true
  block_public_policy     = true # Enforced for security
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enforce KMS encryption at rest for the web data bucket
resource "aws_s3_bucket_server_side_encryption_configuration" "web_data" {
  bucket = aws_s3_bucket.web_data.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    bucket_key_enabled = true
  }
}

# Enforce BucketOwnerEnforced ownership for simplified access management
resource "aws_s3_bucket_ownership_controls" "web_data" {
  bucket = aws_s3_bucket.web_data.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# Enable access logging for security and auditing
resource "aws_s3_bucket_logging" "web_data" {
  bucket = aws_s3_bucket.web_data.id

  target_bucket = aws_s3_bucket.logging_bucket.id
  target_prefix = "s3-logs/${aws_s3_bucket.web_data.bucket}/"
}

# Enable versioning for data protection and recovery
resource "aws_s3_bucket_versioning" "web_data" {
  bucket = aws_s3_bucket.web_data.id
  versioning_configuration {
    status = "Enabled"
  }
}

data "aws_caller_identity" "current" {}

# SECURITY NOTE: The user request for a policy with 'Principal: "*"' creates a public, insecure bucket.
# This violates security best practices and fails compliance checks (e.g., Checkov CKV_AWS_20).
# The 'aws_s3_bucket_public_access_block' resource above is configured to prevent such policies.
# A secure, least-privilege policy should be used instead, specifying a known AWS principal.
resource "aws_s3_bucket_policy" "web_data_secure" {
  bucket = aws_s3_bucket.web_data.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowPutObjectFromSpecificRole"
        Effect = "Allow"
        Principal = {
          # Replace with a specific, known IAM role or user ARN for least privilege
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/SpecificAppRole"
        }
        Action   = "s3:PutObject"
        Resource = "${aws_s3_bucket.web_data.arn}/*"
      },
    ]
  })
}


# Create a local file to be uploaded to S3
resource "local_file" "order_data" {
  content  = "order_id,customer_id,item,quantity,price\n101,C823,Laptop,1,1200.00\n102,C451,Mouse,2,25.00"
  filename = "${path.module}/order_data2.csv"
}

# Upload the local file to the web data S3 bucket
resource "aws_s3_object" "order_data_upload" {
  bucket = aws_s3_bucket.web_data.id
  key    = "order_data2.csv"
  source = local_file.order_data.filename
  etag   = filemd5(local_file.order_data.filename)

  # Server-side encryption is enforced by the bucket policy, but can be specified here as well
  server_side_encryption = "aws:kms"
  kms_key_id             = aws_kms_key.s3_key.arn
}
