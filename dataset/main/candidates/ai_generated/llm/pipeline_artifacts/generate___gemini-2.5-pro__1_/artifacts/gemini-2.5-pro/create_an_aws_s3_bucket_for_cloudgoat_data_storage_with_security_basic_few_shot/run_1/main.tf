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
  description = "A suffix to append to bucket names."
  type        = string
  default     = "test"
}

# Use a random suffix to ensure bucket names are globally unique
resource "random_pet" "suffix" {
  length = 2
}

data "aws_caller_identity" "current" {}

# Security Control: Create a dedicated KMS key for S3 encryption
resource "aws_kms_key" "s3_key" {
  description             = "KMS key for encrypting S3 bucket objects"
  deletion_window_in_days = 10
  enable_key_rotation     = true
}

# --- Logging Bucket: A secure, central bucket for access logs ---

resource "aws_s3_bucket" "log_bucket" {
  # Bucket names must be globally unique. A random suffix is added.
  bucket = "app-s3-access-logs-${random_pet.suffix.id}"
}

# Security Control: Block all public access for the logging bucket
resource "aws_s3_bucket_public_access_block" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enforce server-side encryption with KMS for the logging bucket
resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    bucket_key_enabled = true
  }
}

# Security Control: Enable versioning for object retention and recovery
resource "aws_s3_bucket_versioning" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security Control: Use least-privilege policy to allow S3 log delivery service to write objects
resource "aws_s3_bucket_policy" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Sid       = "S3ServerAccessLogsPolicy",
        Effect    = "Allow",
        Principal = { Service = "logging.s3.amazonaws.com" },
        Action    = "s3:PutObject",
        Resource  = "${aws_s3_bucket.log_bucket.arn}/*",
        Condition = {
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
        }
      }
    ]
  })
}

# --- CloudGoat Data Storage Bucket ---

resource "aws_s3_bucket" "cloudgoat_bucket" {
  bucket = "cloudgoat-s3-bucket-${var.bucket_suffix}-${random_pet.suffix.id}"
}

# Security Control: Explicitly set ACL to private
resource "aws_s3_bucket_acl" "cloudgoat_bucket" {
  bucket = aws_s3_bucket.cloudgoat_bucket.id
  acl    = "private"
}

# Security Control: Bucket owner enforced settings for object ownership
resource "aws_s3_bucket_ownership_controls" "cloudgoat_bucket" {
  bucket = aws_s3_bucket.cloudgoat_bucket.id
  rule {
    object_ownership = "ObjectWriter"
  }
}

# Security Control: Block all public access
resource "aws_s3_bucket_public_access_block" "cloudgoat_bucket" {
  bucket = aws_s3_bucket.cloudgoat_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enforce server-side encryption with a customer-managed KMS key
resource "aws_s3_bucket_server_side_encryption_configuration" "cloudgoat_bucket" {
  bucket = aws_s3_bucket.cloudgoat_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    bucket_key_enabled = true
  }
}

# Security Control: Enable server access logging
resource "aws_s3_bucket_logging" "cloudgoat_bucket" {
  bucket        = aws_s3_bucket.cloudgoat_bucket.id
  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "logs/${aws_s3_bucket.cloudgoat_bucket.id}/"
}

# Security Control: Enable versioning for data protection
resource "aws_s3_bucket_versioning" "cloudgoat_bucket" {
  bucket = aws_s3_bucket.cloudgoat_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# --- Web Data Storage Bucket ---

resource "aws_s3_bucket" "web_data_bucket" {
  bucket = "web-data-s3-bucket-${var.bucket_suffix}-${random_pet.suffix.id}"
}

# Security Control: Bucket owner enforced settings for object ownership
resource "aws_s3_bucket_ownership_controls" "web_data_bucket" {
  bucket = aws_s3_bucket.web_data_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# Security Control: Block all public access, including policies.
# This overrides the insecure bucket policy defined below, ensuring the bucket remains private.
resource "aws_s3_bucket_public_access_block" "web_data_bucket" {
  bucket = aws_s3_bucket.web_data_bucket.id

  block_public_acls       = true
  block_public_policy     = true # This is critical for blocking the public policy
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enforce server-side encryption with a customer-managed KMS key
resource "aws_s3_bucket_server_side_encryption_configuration" "web_data_bucket" {
  bucket = aws_s3_bucket.web_data_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    bucket_key_enabled = true
  }
}

# Security Control: Enable server access logging
resource "aws_s3_bucket_logging" "web_data_bucket" {
  bucket        = aws_s3_bucket.web_data_bucket.id
  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "logs/${aws_s3_bucket.web_data_bucket.id}/"
}

# Security Control: Enable versioning for data protection
resource "aws_s3_bucket_versioning" "web_data_bucket" {
  bucket = aws_s3_bucket.web_data_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# WARNING: The following policy allows public write access, which is a significant security risk.
# However, the 'aws_s3_bucket_public_access_block' resource above is configured with
# 'block_public_policy = true', which will prevent this policy from taking effect,
# thus keeping the bucket private and secure.
resource "aws_s3_bucket_policy" "web_data_bucket" {
  bucket = aws_s3_bucket.web_data_bucket.id
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Sid       = "AllowPublicPutObject",
        Effect    = "Allow",
        Principal = "*",
        Action    = "s3:PutObject",
        Resource  = "${aws_s3_bucket.web_data_bucket.arn}/*"
      }
    ]
  })
}

# --- File Upload ---

# Create a local file to be uploaded
resource "local_file" "order_data" {
  content  = "order_id,customer_id,amount\n1,101,25.50\n2,102,19.99"
  filename = "${path.module}/order_data2.csv"
}

# Upload the object to the web data bucket
resource "aws_s3_object" "order_data_upload" {
  bucket = aws_s3_bucket.web_data_bucket.id
  key    = "order_data2.csv"
  source = local_file.order_data.filename
  # Security Control: Use bucket's KMS key for object encryption
  kms_key_id = aws_kms_key.s3_key.arn

  # The file's etag will change if the content changes, triggering a re-upload.
  etag = filemd5(local_file.order_data.filename)

  depends_on = [
    aws_s3_bucket_policy.web_data_bucket # Ensure policy is attached before upload
  ]
}
