# AWS Provider Configuration
provider "aws" {
  region = "us-west-2"
}

# S3 Bucket
resource "aws_s3_bucket" "mybucket" {
  bucket = "mybucket"
  acl    = "private"
}

# S3 Bucket Versioning
resource "aws_s3_bucket_versioning" "versioning" {
  bucket = aws_s3_bucket.mybucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# S3 Bucket Server-Side Encryption
resource "aws_s3_bucket_server_side_encryption_configuration" "encryption" {
  bucket = aws_s3_bucket.mybucket.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# S3 Bucket Object Lock Configuration
resource "aws_s3_bucket_object_lock_configuration" "object_lock" {
  bucket = aws_s3_bucket.mybucket.id
  rule {
    default_retention {
      mode = "COMPLIANCE"
      days = 5
    }
  }
}
