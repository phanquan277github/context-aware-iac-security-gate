provider "aws" {
  version = "~> 4.0"
}

resource "aws_s3_bucket" "test_bucket" {
  bucket        = "test-bucket"
  acl           = "private"
  force_destroy = false
  enable_versioning = true

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  tags = {
    Name        = "test-bucket"
    Environment = "production"
  }
}

resource "aws_s3_bucket_public_access_block" "test_bucket" {
  bucket = aws_s3_bucket.test_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
