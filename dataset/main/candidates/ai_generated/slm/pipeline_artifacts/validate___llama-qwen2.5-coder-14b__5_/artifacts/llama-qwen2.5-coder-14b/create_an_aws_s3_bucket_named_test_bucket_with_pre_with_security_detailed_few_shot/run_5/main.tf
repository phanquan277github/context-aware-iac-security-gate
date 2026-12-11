provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "test_bucket" {
  bucket = "test-bucket"
  acl    = "private"
  force_destroy = false

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  versioning {
    enabled = true
  }

  logging {
    target_bucket = "log-bucket"
    target_prefix = "test-bucket-logs/"
  }

  lifecycle {
    prevent_destroy = true
  }

  tags = {
    Name        = "TestBucket"
    Environment = "production"
  }
}

resource "aws_s3_bucket_public_access_block" "test_bucket_public_access_block" {
  bucket = aws_s3_bucket.test_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
