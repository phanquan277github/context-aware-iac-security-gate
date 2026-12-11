provider "aws" {
  region     = "us-east-1"
  access_key = "your_access_key"
  secret_key = "your_secret_key"
}

resource "aws_s3_bucket" "secure_bucket" {
  bucket = "test-bucket"

  lifecycle_rule {
    id      = "preventive-destruction"
    enabled = true

    abort_incomplete_multipart_upload_days = 1
    expiration {
      days = 1
    }
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = "your_kms_key_id"
        sse_algorithm     = "aws:kms"
      }
    }
  }

  acl = "private"
}

resource "aws_s3_bucket_public_access_block" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_logging" "secure_bucket" {
  bucket        = aws_s3_bucket.secure_bucket.id
  target_bucket = var.logging_bucket_id
  target_prefix = "s3-access-logs/${aws_s3_bucket.secure_bucket.id}/"
}

resource "aws_s3_bucket_versioning" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}
