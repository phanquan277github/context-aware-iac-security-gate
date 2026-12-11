provider "aws" {
  region = "us-west-2"
}

resource "aws_kms_key" "kms" {
  description             = "KMS key for S3 encryption"
  deletion_window_in_days = 10
}

resource "aws_s3_bucket" "s3" {
  bucket = "my-example-bucket"
}

resource "aws_s3_bucket_server_side_encryption_configuration" "sse" {
  bucket = aws_s3_bucket.s3.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.kms.arn
      sse_algorithm     = "aws:kms"
    }
  }
}
