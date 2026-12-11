provider "aws" {
  region = "us-west-2"
}

resource "aws_kms_key" "kms_key" {
  description = "KMS key for S3 bucket"
  deletion_window_in_days = 7
}

resource "aws_s3_bucket" "bucket" {
  bucket = "my-s3-bucket"
}

resource "aws_s3_bucket_server_side_encryption_configuration" "sse_bucket" {
  bucket = aws_s3_bucket.bucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.kms_key.arn
      s3_bucket_encryption {
        server_side_encryption_algorithm = "aws:kms"
      }
    }
  }
}
