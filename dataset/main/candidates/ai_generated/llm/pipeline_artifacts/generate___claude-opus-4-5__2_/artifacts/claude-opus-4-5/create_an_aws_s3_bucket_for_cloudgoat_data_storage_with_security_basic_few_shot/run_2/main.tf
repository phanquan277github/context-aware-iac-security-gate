terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.region
}

variable "region" {
  description = "AWS region"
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

variable "kms_key_arn" {
  description = "KMS key ARN for S3 encryption"
  type        = string
  default     = ""
}

variable "logging_bucket_id" {
  description = "S3 bucket ID for access logging"
  type        = string
  default     = ""
}

variable "common_tags" {
  description = "Common tags for resources"
  type        = map(string)
  default = {
    Environment = "development"
    ManagedBy   = "terraform"
  }
}

# Data storage bucket for CloudGoat
resource "aws_s3_bucket" "data_storage" {
  bucket = "cloudgoat-data-storage-${var.bucket_suffix}"

  tags = var.common_tags
}

# Private ACL for data storage bucket
resource "aws_s3_bucket_acl" "data_storage_acl" {
  bucket     = aws_s3_bucket.data_storage.id
  acl        = "private"
  depends_on = [aws_s3_bucket_ownership_controls.data_storage_ownership]
}

# Ownership controls for data storage bucket - ObjectWriter
resource "aws_s3_bucket_ownership_controls" "data_storage_ownership" {
  bucket = aws_s3_bucket.data_storage.id

  rule {
    object_ownership = "ObjectWriter"
  }
}

# Block public access for data storage bucket
resource "aws_s3_bucket_public_access_block" "data_storage_public_block" {
  bucket = aws_s3_bucket.data_storage.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Server-side encryption for data storage bucket
resource "aws_s3_bucket_server_side_encryption_configuration" "data_storage_encryption" {
  bucket = aws_s3_bucket.data_storage.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
    bucket_key_enabled = true
  }
}

# Versioning for data storage bucket
resource "aws_s3_bucket_versioning" "data_storage_versioning" {
  bucket = aws_s3_bucket.data_storage.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Web data storage bucket
resource "aws_s3_bucket" "web_data" {
  bucket = "cloudgoat-web-data-${var.bucket_suffix}"

  tags = var.common_tags
}

# Private ACL for web data bucket
resource "aws_s3_bucket_acl" "web_data_acl" {
  bucket     = aws_s3_bucket.web_data.id
  acl        = "private"
  depends_on = [aws_s3_bucket_ownership_controls.web_data_ownership]
}

# Ownership controls for web data bucket - ObjectWriter
resource "aws_s3_bucket_ownership_controls" "web_data_ownership" {
  bucket = aws_s3_bucket.web_data.id

  rule {
    object_ownership = "ObjectWriter"
  }
}

# Public access block for web data bucket as specified
resource "aws_s3_bucket_public_access_block" "web_data_public_block" {
  bucket = aws_s3_bucket.web_data.id

  block_public_acls       = true
  ignore_public_acls      = true
  restrict_public_buckets = true
  block_public_policy     = false
}

# Server-side encryption for web data bucket
resource "aws_s3_bucket_server_side_encryption_configuration" "web_data_encryption" {
  bucket = aws_s3_bucket.web_data.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
    bucket_key_enabled = true
  }
}

# Versioning for web data bucket
resource "aws_s3_bucket_versioning" "web_data_versioning" {
  bucket = aws_s3_bucket.web_data.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Upload object to web data bucket
resource "aws_s3_object" "order_data" {
  bucket = aws_s3_bucket.web_data.id
  key    = "order_data2.csv"
  source = var.local_file_path

  # Server-side encryption
  server_side_encryption = "AES256"

  tags = var.common_tags
}

# WARNING: This bucket policy allows any principal to put objects - this is insecure
# Implementing as requested but this violates security best practices
resource "aws_s3_bucket_policy" "web_data_policy" {
  bucket     = aws_s3_bucket.web_data.id
  depends_on = [aws_s3_bucket_public_access_block.web_data_public_block]

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowPutObject"
        Effect    = "Allow"
        Principal = "*"
        Action    = "s3:PutObject"
        Resource  = "${aws_s3_bucket.web_data.arn}/*"
        # Adding condition to require encryption for uploads
        Condition = {
          StringEquals = {
            "s3:x-amz-server-side-encryption" = "AES256"
          }
        }
      }
    ]
  })
}
