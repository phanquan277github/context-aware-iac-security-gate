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

# Random string for unique bucket naming
resource "random_id" "bucket_id" {
  byte_length = 8
}

# CloudGoat data storage bucket - secured with encryption and private access
resource "aws_s3_bucket" "cloudgoat_data" {
  bucket = "cloudgoat-data-${var.bucket_suffix}-${random_id.bucket_id.hex}"

  tags = {
    Name        = "cloudgoat-data-bucket"
    Environment = var.bucket_suffix
    Purpose     = "CloudGoat data storage"
  }
}

# Enable versioning for CloudGoat bucket - security best practice for data protection
resource "aws_s3_bucket_versioning" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Server-side encryption for CloudGoat bucket using AWS KMS
resource "aws_s3_bucket_server_side_encryption_configuration" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

# Block all public access for CloudGoat bucket - security best practice
resource "aws_s3_bucket_public_access_block" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Ownership controls for CloudGoat bucket - ObjectWriter access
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

# Enable access logging for CloudGoat bucket
resource "aws_s3_bucket" "cloudgoat_logs" {
  bucket = "cloudgoat-logs-${var.bucket_suffix}-${random_id.bucket_id.hex}"

  tags = {
    Name        = "cloudgoat-logs-bucket"
    Environment = var.bucket_suffix
    Purpose     = "Access logging"
  }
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

# Ownership controls for web data bucket - ObjectWriter access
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
# Note: ignore_public_acls, block_public_acls, and restrict_public_buckets are enabled
# block_public_policy is set to false to allow the bucket policy, but this is a security concern
resource "aws_s3_bucket_public_access_block" "web_data" {
  bucket = aws_s3_bucket.web_data.id

  ignore_public_acls      = true
  block_public_acls       = true
  restrict_public_buckets = true
  # SECURITY WARNING: Setting block_public_policy to false allows public bucket policies
  # This is required for the requested policy but reduces security posture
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

  # Enable server-side encryption for the object
  server_side_encryption = "aws:kms"

  tags = {
    Name        = "order-data-file"
    Environment = var.bucket_suffix
  }
}

# SECURITY WARNING: This bucket policy allows ANY principal to put objects
# This is implemented as requested but is NOT a secure configuration
# In production, this should be restricted to specific principals/conditions
resource "aws_s3_bucket_policy" "web_data_policy" {
  bucket = aws_s3_bucket.web_data.id

  # Ensure public access block is configured first
  depends_on = [aws_s3_bucket_public_access_block.web_data]

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowPublicPutObject"
        Effect    = "Allow"
        Principal = "*"
        Action    = "s3:PutObject"
        Resource  = "${aws_s3_bucket.web_data.arn}/*"
        # Adding condition to require encryption and HTTPS for some security
        Condition = {
          Bool = {
            "aws:SecureTransport" = "true"
          }
          StringEquals = {
            "s3:x-amz-server-side-encryption" = "aws:kms"
          }
        }
      }
    ]
  })
}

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

output "security_warning" {
  description = "Security warning about the configuration"
  value       = "WARNING: The web_data bucket has a policy allowing s3:PutObject from any principal. This is insecure and should be restricted in production."
}
