provider "aws" {
  version = "~> 5.0"
  region  = "us-west-2"
}

resource "aws_kms_key" "main" {
  description = "Key used for S3 encryption"
  deletion_window_in_days = 10
}

resource "aws_s3_bucket" "main" {
  bucket = "my-s3-bucket"
}

resource "aws_s3_bucket_server_side_encryption_configuration" "main" {
  bucket = aws_s3_bucket.main.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.main.arn
      sse_algorithm     = "aws:kms"
    }
  }
}
