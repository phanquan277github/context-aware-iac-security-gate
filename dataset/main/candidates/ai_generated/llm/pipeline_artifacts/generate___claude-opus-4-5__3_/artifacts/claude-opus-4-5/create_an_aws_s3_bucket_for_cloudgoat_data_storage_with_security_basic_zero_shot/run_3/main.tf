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
  region = var.aws_region
}

variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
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

# Random string for unique bucket naming
resource "random_id" "bucket_id" {
  byte_length = 4
}

# KMS key for S3 bucket encryption
resource "aws_kms_key" "s3_key" {
  description             = "KMS key for S3 bucket encryption"
  deletion_window_in_days = 7
  enable_key_rotation     = true

  tags = {
    Name        = "s3-encryption-key"
    Environment = var.bucket_suffix
  }
}

resource "aws_kms_alias" "s3_key_alias" {
  name          = "alias/s3-cloudgoat-${var.bucket_suffix}"
  target_key_id = aws_kms_key.s3_key.key_id
}

# CloudGoat data storage bucket
resource "aws_s3_bucket" "cloudgoat_data" {
  bucket = "cloudgoat-data-${var.bucket_suffix}-${random_id.bucket_id.hex}"

  tags = {
    Name        = "cloudgoat-data-${var.bucket_suffix}"
    Environment = var.bucket_suffix
    Purpose     = "CloudGoat data storage"
  }
}

# Enable versioning for CloudGoat bucket - security best practice
resource "aws_s3_bucket_versioning" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Server-side encryption for CloudGoat bucket using KMS
resource "aws_s3_bucket_server_side_encryption_configuration" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

# Ownership controls for CloudGoat bucket - ObjectWriter
resource "aws_s3_bucket_ownership_controls" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  rule {
    object_ownership = "ObjectWriter"
  }
}

# Private ACL for CloudGoat bucket
resource "aws_s3_bucket_acl" "cloudgoat_data" {
  depends_on = [aws_s3_bucket_ownership_controls.cloudgoat_data]
  bucket     = aws_s3_bucket.cloudgoat_data.id
  acl        = "private"
}

# Block all public access for CloudGoat bucket - security best practice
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
    Name        = "cloudgoat-logs-${var.bucket_suffix}"
    Environment = var.bucket_suffix
    Purpose     = "S3 access logging"
  }
}

resource "aws_s3_bucket_versioning" "cloudgoat_logs" {
  bucket = aws_s3_bucket.cloudgoat_logs.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "cloudgoat_logs" {
  bucket = aws_s3_bucket.cloudgoat_logs.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "cloudgoat_logs" {
  bucket = aws_s3_bucket.cloudgoat_logs.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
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
    Name        = "web-data-${var.bucket_suffix}"
    Environment = var.bucket_suffix
    Purpose     = "Web data storage"
  }
}

# Enable versioning for web data bucket - security best practice
resource "aws_s3_bucket_versioning" "web_data" {
  bucket = aws_s3_bucket.web_data.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Server-side encryption for web data bucket using KMS
resource "aws_s3_bucket_server_side_encryption_configuration" "web_data" {
  bucket = aws_s3_bucket.web_data.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

# Ownership controls for web data bucket - ObjectWriter
resource "aws_s3_bucket_ownership_controls" "web_data" {
  bucket = aws_s3_bucket.web_data.id
  rule {
    object_ownership = "ObjectWriter"
  }
}

# Private ACL for web data bucket
resource "aws_s3_bucket_acl" "web_data" {
  depends_on = [aws_s3_bucket_ownership_controls.web_data]
  bucket     = aws_s3_bucket.web_data.id
  acl        = "private"
}

# Public access block for web data bucket as requested
# Note: block_public_policy is set to false to allow the bucket policy below
# SECURITY WARNING: The requested bucket policy with Principal "*" is insecure
# In production, restrict the Principal to specific AWS accounts or IAM entities
resource "aws_s3_bucket_public_access_block" "web_data" {
  bucket = aws_s3_bucket.web_data.id

  block_public_acls       = true
  ignore_public_acls      = true
  restrict_public_buckets = true
  # Setting to false to allow bucket policy attachment as requested
  # SECURITY NOTE: This weakens the security posture
  block_public_policy = false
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

  # Use KMS encryption for the object
  server_side_encryption = "aws:kms"
  kms_key_id             = aws_kms_key.s3_key.arn

  tags = {
    Name        = "order_data2"
    Environment = var.bucket_suffix
  }
}

# Bucket policy for web data bucket
# SECURITY WARNING: Using Principal "*" allows ANY entity to put objects
# This is a significant security risk and should be restricted in production
# Consider using specific AWS account IDs, IAM roles, or conditions (e.g., VPC endpoint, source IP)
resource "aws_s3_bucket_policy" "web_data" {
  bucket = aws_s3_bucket.web_data.id

  # Ensure public access block is configured before applying policy
  depends_on = [aws_s3_bucket_public_access_block.web_data]

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowPutObject"
        Effect = "Allow"
        # SECURITY WARNING: Wildcard principal is insecure
        # In production, replace with specific principals like:
        # "Principal": {"AWS": "arn:aws:iam::ACCOUNT-ID:role/specific-role"}
        Principal = "*"
        Action    = "s3:PutObject"
        Resource  = "${aws_s3_bucket.web_data.arn}/*"
        # Adding conditions to enhance security
        Condition = {
          # Require HTTPS for all requests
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
  description = "ARN of the KMS key used for encryption"
  value       = aws_kms_key.s3_key.arn
}
