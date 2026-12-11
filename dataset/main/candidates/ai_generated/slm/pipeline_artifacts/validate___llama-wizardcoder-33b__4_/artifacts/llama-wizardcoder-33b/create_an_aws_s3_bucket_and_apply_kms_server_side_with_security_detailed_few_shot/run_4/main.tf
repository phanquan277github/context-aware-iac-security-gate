provider "aws" {
  region     = "us-west-2"
  access_key = "my-access-key"
  secret_key = "my-secret-key"
}

resource "aws_kms_key" "s3_key" {
  description             = "KMS key for S3 bucket"
  deletion_window_in_days = 10
}

resource "aws_s3_bucket" "my_s3_bucket" {
  bucket = "my-s3-bucket"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = aws_kms_key.s3_key.arn
        sse_algorithm     = "aws:kms"
      }
    }
  }
}
