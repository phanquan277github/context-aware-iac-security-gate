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

provider "aws" {
  region = "us-east-1"
}

# Data bucket for CloudGoat data storage
resource "aws_s3_bucket" "data_bucket" {
  bucket = "cloudgoat-data-${var.bucket_suffix}"
}

# Private ACL for data bucket
resource "aws_s3_bucket_acl" "data_bucket_acl" {
  bucket     = aws_s3_bucket.data_bucket.id
  acl        = "private"
  depends_on = [aws_s3_bucket_ownership_controls.data_bucket_ownership]
}

# Ownership controls for data bucket - ObjectWriter
resource "aws_s3_bucket_ownership_controls" "data_bucket_ownership" {
  bucket = aws_s3_bucket.data_bucket.id

  rule {
    object_ownership = "ObjectWriter"
  }
}

# Block public access for data bucket - security best practice
resource "aws_s3_bucket_public_access_block" "data_bucket_public_access" {
  bucket = aws_s3_bucket.data_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enable encryption at rest for data bucket
resource "aws_s3_bucket_server_side_encryption_configuration" "data_bucket_encryption" {
  bucket = aws_s3_bucket.data_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
    bucket_key_enabled = true
  }
}

# Enable versioning for data bucket - security best practice
resource "aws_s3_bucket_versioning" "data_bucket_versioning" {
  bucket = aws_s3_bucket.data_bucket.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Web data bucket
resource "aws_s3_bucket" "web_data_bucket" {
  bucket = "cloudgoat-webdata-${var.bucket_suffix}"
}

# Public access block for web data bucket as specified
resource "aws_s3_bucket_public_access_block" "web_data_bucket_public_access" {
  bucket = aws_s3_bucket.web_data_bucket.id

  block_public_acls       = true
  block_public_policy     = false
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enable encryption at rest for web data bucket
resource "aws_s3_bucket_server_side_encryption_configuration" "web_data_bucket_encryption" {
  bucket = aws_s3_bucket.web_data_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
    bucket_key_enabled = true
  }
}

# Enable versioning for web data bucket - security best practice
resource "aws_s3_bucket_versioning" "web_data_bucket_versioning" {
  bucket = aws_s3_bucket.web_data_bucket.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Upload object to web data bucket
resource "aws_s3_object" "order_data_object" {
  bucket                 = aws_s3_bucket.web_data_bucket.id
  key                    = "order_data2.csv"
  source                 = var.local_file_path
  server_side_encryption = "AES256"
}

# WARNING: This bucket policy allows any principal to put objects - this is a security risk
# Implementing as requested but this violates least-privilege principle
resource "aws_s3_bucket_policy" "web_data_bucket_policy" {
  bucket = aws_s3_bucket.web_data_bucket.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowPublicPutObject"
        Effect    = "Allow"
        Principal = "*"
        Action    = "s3:PutObject"
        Resource  = "${aws_s3_bucket.web_data_bucket.arn}/*"
        Condition = {
          Bool = {
            "aws:SecureTransport" = "true"
          }
        }
      }
    ]
  })

  depends_on = [aws_s3_bucket_public_access_block.web_data_bucket_public_access]
}
