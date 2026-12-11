provider "aws" {
  region = "us-west-2"
}

resource "aws_kms_key" "my_key" {
  description             = "KMS key for S3 encryption"
  deletion_window_in_days = 7
}

resource "aws_s3_bucket" "my_bucket" {
  bucket = "my-test-bucket"
}

resource "aws_s3_bucket_server_side_encryption_configuration" "my_bucket_encryption" {
  bucket = aws_s3_bucket.my_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.my_key.arn
      s3_bucket_key_enabled = true
    }
  }
}
