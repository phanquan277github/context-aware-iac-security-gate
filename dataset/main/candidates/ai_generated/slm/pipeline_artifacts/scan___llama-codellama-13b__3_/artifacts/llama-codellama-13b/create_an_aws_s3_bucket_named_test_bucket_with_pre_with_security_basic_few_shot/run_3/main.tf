# Test S3 Bucket
resource "aws_s3_bucket" "test_bucket" {
  bucket = "test-bucket"
}

# Public Access Block
resource "aws_s3_bucket_public_access_block" "test_bucket" {
  bucket = aws_s3_bucket.test_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Server-side encryption
resource "aws_s3_bucket_server_side_encryption_configuration" "test_bucket" {
  bucket = aws_s3_bucket.test_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Preventive destruction measures
resource "aws_s3_bucket_object" "preventive_destruction" {
  bucket                  = aws_s3_bucket.test_bucket.id
  key                     = "preventive_destruction.txt"
  server_side_encryption = "AES256"
  acl                     = "private"

  content = "This object is kept to prevent accidental bucket destruction."
}

# Dependency
depends_on = [aws_s3_bucket_object.preventive_destruction]
