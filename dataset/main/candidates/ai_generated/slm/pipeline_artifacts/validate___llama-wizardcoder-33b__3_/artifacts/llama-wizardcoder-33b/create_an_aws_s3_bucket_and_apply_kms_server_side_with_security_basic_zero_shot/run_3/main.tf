provider "aws" {
  region  = "us-west-2"
  version = "~> 2.45"
}

resource "aws_kms_key" "kms_key" {
  description             = "KMS key for S3 bucket server-side encryption"
  deletion_window_in_days = 7
}

resource "aws_s3_bucket" "example_bucket" {
  bucket = "my-bucket"
  acl    = "private"

  versioning {
    enabled = true
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = aws_kms_key.kms_key.arn
        s3_bucket_name    = aws_s3_bucket.example_bucket.id
      }
    }
  }
}
