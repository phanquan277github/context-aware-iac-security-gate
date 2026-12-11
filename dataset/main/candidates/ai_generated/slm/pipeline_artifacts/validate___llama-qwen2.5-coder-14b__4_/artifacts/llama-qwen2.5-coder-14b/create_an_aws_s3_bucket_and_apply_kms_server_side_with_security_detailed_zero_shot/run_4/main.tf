provider "aws" {
  region = "us-west-2"
}

resource "aws_kms_key" "example_key" {
  description = "Example KMS Key for S3 Encryption"
  deletion_window_in_days = 30
  enable_key_rotation = true
}

resource "aws_s3_bucket" "example_bucket" {
  bucket = "example-bucket-unique-name"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "aws:kms"
        kms_master_key_id = aws_kms_key.example_key.arn
      }
    }
  }
}

resource "aws_s3_bucket_public_access_block" "example_bucket_public_access" {
  bucket = aws_s3_bucket.example_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_logging" "example_bucket_logging" {
  bucket = aws_s3_bucket.example_bucket.id

  target_bucket = aws_s3_bucket.example_bucket.id
  target_prefix = "log/"

  log_file_prefix = "log/"
}
