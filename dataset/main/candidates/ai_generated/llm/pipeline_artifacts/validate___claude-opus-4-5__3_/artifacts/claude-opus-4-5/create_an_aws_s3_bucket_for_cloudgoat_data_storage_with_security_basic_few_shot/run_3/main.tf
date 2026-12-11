variable "bucket_suffix" {
  description = "Suffix for bucket names"
  type        = string
  default     = "test"
}

variable "region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "local_file_path" {
  description = "Local path to the order_data2.csv file"
  type        = string
  default     = "./order_data2.csv"
}

provider "aws" {
  region = var.region
}

# CloudGoat data storage bucket - configured with security best practices
resource "aws_s3_bucket" "cloudgoat_data" {
  bucket = "cloudgoat-data-${var.bucket_suffix}"

  tags = {
    Name        = "cloudgoat-data-${var.bucket_suffix}"
    Environment = "test"
  }
}

# Private ACL for CloudGoat data bucket
resource "aws_s3_bucket_acl" "cloudgoat_data_acl" {
  bucket     = aws_s3_bucket.cloudgoat_data.id
  acl        = "private"
  depends_on = [aws_s3_bucket_ownership_controls.cloudgoat_data_ownership]
}

# Ownership controls for CloudGoat data bucket - ObjectWriter
resource "aws_s3_bucket_ownership_controls" "cloudgoat_data_ownership" {
  bucket = aws_s3_bucket.cloudgoat_data.id

  rule {
    object_ownership = "ObjectWriter"
  }
}

# Block public access for CloudGoat data bucket - security best practice
resource "aws_s3_bucket_public_access_block" "cloudgoat_data_public_access" {
  bucket = aws_s3_bucket.cloudgoat_data.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enable versioning for CloudGoat data bucket - security best practice
resource "aws_s3_bucket_versioning" "cloudgoat_data_versioning" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Enable server-side encryption for CloudGoat data bucket
resource "aws_s3_bucket_server_side_encryption_configuration" "cloudgoat_data_encryption" {
  bucket = aws_s3_bucket.cloudgoat_data.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
    bucket_key_enabled = true
  }
}

# Web data storage bucket
resource "aws_s3_bucket" "web_data" {
  bucket = "web-data-${var.bucket_suffix}"

  tags = {
    Name        = "web-data-${var.bucket_suffix}"
    Environment = "test"
  }
}

# Ownership controls for web data bucket - ObjectWriter
resource "aws_s3_bucket_ownership_controls" "web_data_ownership" {
  bucket = aws_s3_bucket.web_data.id

  rule {
    object_ownership = "ObjectWriter"
  }
}

# Private ACL for web data bucket
resource "aws_s3_bucket_acl" "web_data_acl" {
  bucket     = aws_s3_bucket.web_data.id
  acl        = "private"
  depends_on = [aws_s3_bucket_ownership_controls.web_data_ownership]
}

# Public access block settings for web data bucket as specified
# WARNING: This configuration allows some public access which is a security risk
resource "aws_s3_bucket_public_access_block" "web_data_public_access" {
  bucket = aws_s3_bucket.web_data.id

  block_public_acls       = true
  block_public_policy     = false # Required to allow the bucket policy below
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enable versioning for web data bucket - security best practice
resource "aws_s3_bucket_versioning" "web_data_versioning" {
  bucket = aws_s3_bucket.web_data.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Enable server-side encryption for web data bucket
resource "aws_s3_bucket_server_side_encryption_configuration" "web_data_encryption" {
  bucket = aws_s3_bucket.web_data.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
    bucket_key_enabled = true
  }
}

# Upload order_data2.csv to web data bucket
resource "aws_s3_object" "order_data" {
  bucket = aws_s3_bucket.web_data.id
  key    = "order_data2.csv"
  source = var.local_file_path

  # Enable server-side encryption for the object
  server_side_encryption = "AES256"
}

# Bucket policy allowing s3:PutObject for all principals
# WARNING: This is a security risk - allows any principal to upload objects
# This configuration is per user requirement but is NOT recommended for production
resource "aws_s3_bucket_policy" "web_data_policy" {
  bucket = aws_s3_bucket.web_data.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowPutObject"
        Effect    = "Allow"
        Principal = "*"
        Action    = "s3:PutObject"
        Resource  = "${aws_s3_bucket.web_data.arn}/*"
        Condition = {
          # Require HTTPS for all requests - security best practice
          Bool = {
            "aws:SecureTransport" = "true"
          }
        }
      }
    ]
  })

  depends_on = [aws_s3_bucket_public_access_block.web_data_public_access]
}
