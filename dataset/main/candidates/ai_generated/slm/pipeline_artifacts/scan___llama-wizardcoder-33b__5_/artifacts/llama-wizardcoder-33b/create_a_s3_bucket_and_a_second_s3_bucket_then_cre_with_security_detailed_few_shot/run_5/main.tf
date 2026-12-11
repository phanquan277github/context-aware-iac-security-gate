provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "example_bucket" {
  bucket = "example-bucket"
}

resource "aws_s3_bucket" "log_bucket" {
  bucket = "log-bucket"
}

resource "aws_s3_bucket_logging" "example_logging" {
  bucket = aws_s3_bucket.example_bucket.id

  target_bucket = aws_s3_bucket.log_bucket.id

  target_prefix = "log/"
}

resource "aws_s3_bucket_server_side_encryption_configuration" "example_encryption" {
  bucket = aws_s3_bucket.example_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.example_key.arn
      sse_algorithm     = "aws:kms"
    }
  }
}

resource "aws_kms_key" "example_key" {
  description             = "Example Key"
  deletion_window_in_days = 7
}

resource "aws_s3_bucket_versioning" "example_versioning" {
  bucket = aws_s3_bucket.example_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_public_access_block" "example_block" {
  bucket = aws_s3_bucket.example_bucket.id
  block_public_acls       = true
  block_public_policy    = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
