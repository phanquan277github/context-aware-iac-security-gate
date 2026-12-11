provider "aws" {
  region  = "us-west-2"
  version = "~> 2.45"
}

resource "aws_kms_key" "example" {
  description         = "KMS key for S3 encryption"
  deletion_window_in_days = 7
  enable_key_rotation = true
}

resource "aws_s3_bucket" "example" {
  bucket = "your-bucket-name"
}

resource "aws_s3_bucket_server_side_encryption_configuration" "example" {
  bucket = aws_s3_bucket.example.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.example.arn
      s3_bucket_name     = aws_s3_bucket.example.bucket
      kms_data_key_rotation_period = "AUTOMATIC"
    }
  }
}
