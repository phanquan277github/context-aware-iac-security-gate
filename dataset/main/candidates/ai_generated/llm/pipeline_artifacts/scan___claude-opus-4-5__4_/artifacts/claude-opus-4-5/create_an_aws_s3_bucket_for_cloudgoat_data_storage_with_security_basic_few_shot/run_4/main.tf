variable "bucket_suffix" {
  description = "Suffix for bucket names"
  type        = string
  default     = "test"
}

variable "order_data_file_path" {
  description = "Local file path for order data CSV"
  type        = string
  default     = "order_data2.csv"
}

variable "common_tags" {
  description = "Common tags for all resources"
  type        = map(string)
  default = {
    Environment = "development"
    Project     = "cloudgoat"
  }
}

provider "aws" {
  region = "us-east-1"
}

# CloudGoat data storage bucket - secured with private access
resource "aws_s3_bucket" "cloudgoat_data" {
  bucket = "cloudgoat-data-storage-${var.bucket_suffix}"

  tags = var.common_tags
}

# Private ACL for CloudGoat data bucket
resource "aws_s3_bucket_acl" "cloudgoat_data_acl" {
  bucket     = aws_s3_bucket.cloudgoat_data.id
  acl        = "private"
  depends_on = [aws_s3_bucket_ownership_controls.cloudgoat_data_ownership]
}

# Ownership controls for CloudGoat data bucket
resource "aws_s3_bucket_ownership_controls" "cloudgoat_data_ownership" {
  bucket = aws_s3_bucket.cloudgoat_data.id

  rule {
    object_ownership = "ObjectWriter"
  }
}

# Block public access for CloudGoat data bucket
resource "aws_s3_bucket_public_access_block" "cloudgoat_data_public_access" {
  bucket = aws_s3_bucket.cloudgoat_data.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enable versioning for CloudGoat data bucket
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
  bucket = "web-data-storage-${var.bucket_suffix}"

  tags = var.common_tags
}

# Private ACL for web data bucket
resource "aws_s3_bucket_acl" "web_data_acl" {
  bucket     = aws_s3_bucket.web_data.id
  acl        = "private"
  depends_on = [aws_s3_bucket_ownership_controls.web_data_ownership]
}

# Ownership controls for web data bucket
resource "aws_s3_bucket_ownership_controls" "web_data_ownership" {
  bucket = aws_s3_bucket.web_data.id

  rule {
    object_ownership = "ObjectWriter"
  }
}

# Public access block settings for web data bucket as requested
# WARNING: This configuration allows some public access patterns
resource "aws_s3_bucket_public_access_block" "web_data_public_access" {
  bucket = aws_s3_bucket.web_data.id

  block_public_acls       = true
  block_public_policy     = false # Required for the bucket policy
  ignore_public_acls      = true
  restrict_public_buckets = false # Required for the bucket policy
}

# Enable versioning for web data bucket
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
  source = var.order_data_file_path

  # Ensure encryption for uploaded object
  server_side_encryption = "AES256"

  tags = var.common_tags
}

# Bucket policy allowing s3:PutObject for all principals
# WARNING: This is an insecure configuration that allows any principal to upload objects
# This should only be used for specific use cases with additional controls
resource "aws_s3_bucket_policy" "web_data_policy" {
  bucket     = aws_s3_bucket.web_data.id
  depends_on = [aws_s3_bucket_public_access_block.web_data_public_access]

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowPublicPutObject"
        Effect    = "Allow"
        Principal = "*"
        Action    = "s3:PutObject"
        Resource  = "${aws_s3_bucket.web_data.arn}/*"
        # Adding condition to enforce encryption on uploads
        Condition = {
          StringEquals = {
            "s3:x-amz-server-side-encryption" = "AES256"
          }
        }
      }
    ]
  })
}
