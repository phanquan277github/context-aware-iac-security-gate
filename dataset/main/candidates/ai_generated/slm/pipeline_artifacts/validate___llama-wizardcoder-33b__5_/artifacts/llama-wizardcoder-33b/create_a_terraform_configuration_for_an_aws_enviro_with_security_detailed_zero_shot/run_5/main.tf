provider "aws" {
  version = "~> 5.0"
  region  = "us-west-2"
}

resource "aws_kms_key" "example" {
  description             = "KMS key for S3 encryption"
  deletion_window_in_days = 10
}

resource "aws_s3_bucket" "example" {
  bucket = "my-s3-bucket"
}

resource "aws_s3_bucket_server_side_encryption_configuration" "example" {
  bucket = aws_s3_bucket.example.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.example.arn
      s3_bucket_name    = aws_s3_bucket.example.bucket
      kms_encryption_algorithm = "aws:kms"
    }
  }
}
