provider "aws" {
  region = "us-west-2"
}

resource "aws_kms_key" "example_kms_key" {
  description             = "Example KMS Key for S3 Bucket Encryption"
  deletion_window_in_days = 30
  enable_key_rotation     = true
}

resource "aws_s3_bucket" "example_bucket" {
  bucket = "example-bucket"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = aws_kms_key.example_kms_key.arn
        sse_algorithm     = "aws:kms"
      }
    }
  }
}

resource "aws_s3_bucket_public_access_block" "example_bucket_public_access_block" {
  bucket                  = aws_s3_bucket.example_bucket.bucket
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_logging" "example_bucket_logging" {
  bucket                     = aws_s3_bucket.example_bucket.bucket
  target_bucket              = aws_s3_bucket.example_bucket.bucket
  target_prefix              = "log/"
}

resource "aws_s3_bucket_versioning" "example_bucket_versioning" {
  bucket = aws_s3_bucket.example_bucket.bucket
  versioning {
    status = "Enabled"
  }
}
