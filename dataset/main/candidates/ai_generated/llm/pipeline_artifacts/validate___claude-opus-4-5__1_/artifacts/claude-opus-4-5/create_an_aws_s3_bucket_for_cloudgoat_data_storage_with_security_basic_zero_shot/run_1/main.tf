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
  description = "Local path to the order_data2.csv file"
  type        = string
  default     = "./order_data2.csv"
}

# Random string for unique bucket names
resource "random_id" "bucket_id" {
  byte_length = 8
}

# KMS key for S3 bucket encryption
resource "aws_kms_key" "s3_key" {
  description             = "KMS key for S3 bucket encryption"
  deletion_window_in_days = 7
  enable_key_rotation     = true

  tags = {
    Name        = "cloudgoat-s3-kms-key"
    Environment = var.bucket_suffix
  }
}

resource "aws_kms_alias" "s3_key_alias" {
  name          = "alias/cloudgoat-s3-key-${var.bucket_suffix}"
  target_key_id = aws_kms_key.s3_key.key_id
}

# CloudGoat data storage bucket
resource "aws_s3_bucket" "cloudgoat_data" {
  bucket = "cloudgoat-data-${var.bucket_suffix}-${random_id.bucket_id.hex}"

  tags = {
    Name        = "cloudgoat-data-bucket"
    Environment = var.bucket_suffix
  }
}

# Enable versioning for CloudGoat data bucket
resource "aws_s3_bucket_versioning" "cloudgoat_data_versioning" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Server-side encryption for CloudGoat data bucket
resource "aws_s3_bucket_server_side_encryption_configuration" "cloudgoat_data_encryption" {
  bucket = aws_s3_bucket.cloudgoat_data.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

# Ownership controls for CloudGoat data bucket - ObjectWriter
resource "aws_s3_bucket_ownership_controls" "cloudgoat_data_ownership" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  rule {
    object_ownership = "ObjectWriter"
  }
}

# Private ACL for CloudGoat data bucket
resource "aws_s3_bucket_acl" "cloudgoat_data_acl" {
  depends_on = [aws_s3_bucket_ownership_controls.cloudgoat_data_ownership]
  bucket     = aws_s3_bucket.cloudgoat_data.id
  acl        = "private"
}

# Block all public access for CloudGoat data bucket
resource "aws_s3_bucket_public_access_block" "cloudgoat_data_public_access_block" {
  bucket = aws_s3_bucket.cloudgoat_data.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enable access logging for CloudGoat data bucket
resource "aws_s3_bucket" "cloudgoat_data_logs" {
  bucket = "cloudgoat-data-logs-${var.bucket_suffix}-${random_id.bucket_id.hex}"

  tags = {
    Name        = "cloudgoat-data-logs-bucket"
    Environment = var.bucket_suffix
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "cloudgoat_data_logs_encryption" {
  bucket = aws_s3_bucket.cloudgoat_data_logs.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "cloudgoat_data_logs_public_access_block" {
  bucket = aws_s3_bucket.cloudgoat_data_logs.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_logging" "cloudgoat_data_logging" {
  bucket = aws_s3_bucket.cloudgoat_data.id

  target_bucket = aws_s3_bucket.cloudgoat_data_logs.id
  target_prefix = "cloudgoat-data-logs/"
}

# Web data storage bucket
resource "aws_s3_bucket" "web_data" {
  bucket = "web-data-${var.bucket_suffix}-${random_id.bucket_id.hex}"

  tags = {
    Name        = "web-data-bucket"
    Environment = var.bucket_suffix
  }
}

# Enable versioning for web data bucket
resource "aws_s3_bucket_versioning" "web_data_versioning" {
  bucket = aws_s3_bucket.web_data.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Server-side encryption for web data bucket
resource "aws_s3_bucket_server_side_encryption_configuration" "web_data_encryption" {
  bucket = aws_s3_bucket.web_data.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

# Ownership controls for web data bucket
resource "aws_s3_bucket_ownership_controls" "web_data_ownership" {
  bucket = aws_s3_bucket.web_data.id
  rule {
    object_ownership = "ObjectWriter"
  }
}

# Public access block for web data bucket as requested
# SECURITY NOTE: The requested configuration (ignore_public_acls=true, block_public_acls=true, restrict_public_buckets=true)
# does not block public policies. Combined with the wildcard principal policy below, this creates a security risk.
# block_public_policy is set to false to allow the requested bucket policy, but this is NOT recommended for production.
resource "aws_s3_bucket_public_access_block" "web_data_public_access_block" {
  bucket = aws_s3_bucket.web_data.id

  ignore_public_acls      = true
  block_public_acls       = true
  restrict_public_buckets = true
  block_public_policy     = false # Required for the wildcard principal policy - SECURITY RISK
}

# Enable access logging for web data bucket
resource "aws_s3_bucket" "web_data_logs" {
  bucket = "web-data-logs-${var.bucket_suffix}-${random_id.bucket_id.hex}"

  tags = {
    Name        = "web-data-logs-bucket"
    Environment = var.bucket_suffix
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "web_data_logs_encryption" {
  bucket = aws_s3_bucket.web_data_logs.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "web_data_logs_public_access_block" {
  bucket = aws_s3_bucket.web_data_logs.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_logging" "web_data_logging" {
  bucket = aws_s3_bucket.web_data.id

  target_bucket = aws_s3_bucket.web_data_logs.id
  target_prefix = "web-data-logs/"
}

# Upload order_data2.csv to web data bucket
resource "aws_s3_object" "order_data" {
  bucket = aws_s3_bucket.web_data.id
  key    = "order_data2.csv"
  source = var.local_file_path

  # Ensure encryption at rest
  server_side_encryption = "aws:kms"
  kms_key_id             = aws_kms_key.s3_key.arn

  tags = {
    Name        = "order-data-file"
    Environment = var.bucket_suffix
  }
}

# Bucket policy allowing s3:PutObject for all principals on web data bucket
# SECURITY WARNING: This policy allows ANY principal to upload objects to this bucket.
# This is a significant security risk and should NOT be used in production environments.
# Consider restricting the Principal to specific AWS accounts, IAM roles, or using conditions.
resource "aws_s3_bucket_policy" "web_data_policy" {
  bucket = aws_s3_bucket.web_data.id

  # Ensure public access block is configured first
  depends_on = [aws_s3_bucket_public_access_block.web_data_public_access_block]

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowPutObjectForAllPrincipals"
        Effect    = "Allow"
        Principal = "*"
        Action    = "s3:PutObject"
        Resource  = "${aws_s3_bucket.web_data.arn}/*"
        # Adding condition to require encryption and HTTPS for some security mitigation
        Condition = {
          StringEquals = {
            "s3:x-amz-server-side-encryption" = "aws:kms"
          }
          Bool = {
            "aws:SecureTransport" = "true"
          }
        }
      }
    ]
  })
}

# Outputs
output "cloudgoat_data_bucket_name" {
  description = "Name of the CloudGoat data bucket"
  value       = aws_s3_bucket.cloudgoat_data.id
}

output "cloudgoat_data_bucket_arn" {
  description = "ARN of the CloudGoat data bucket"
  value       = aws_s3_bucket.cloudgoat_data.arn
}

output "web_data_bucket_name" {
  description = "Name of the web data bucket"
  value       = aws_s3_bucket.web_data.id
}

output "web_data_bucket_arn" {
  description = "ARN of the web data bucket"
  value       = aws_s3_bucket.web_data.arn
}

output "kms_key_arn" {
  description = "ARN of the KMS key used for S3 encryption"
  value       = aws_kms_key.s3_key.arn
}
