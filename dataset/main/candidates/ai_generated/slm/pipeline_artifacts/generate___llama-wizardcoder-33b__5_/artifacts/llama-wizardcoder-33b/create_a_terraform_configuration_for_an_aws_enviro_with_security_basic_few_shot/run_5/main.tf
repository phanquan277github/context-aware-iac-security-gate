provider "aws" {
  region = "us-east-1"
}

resource "aws_kms_key" "kms_key" {
  description         = "KMS key for S3 encryption"
  deletion_window_in_days = 10
}

resource "aws_s3_bucket" "s3_bucket" {
  bucket = "my-secure-bucket"
}

resource "aws_s3_bucket_server_side_encryption_configuration" "s3_bucket_encryption" {
  bucket = aws_s3_bucket.s3_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "aws:kms"
      kms_master_key_id = aws_kms_key.kms_key.arn
    }
  }
}
