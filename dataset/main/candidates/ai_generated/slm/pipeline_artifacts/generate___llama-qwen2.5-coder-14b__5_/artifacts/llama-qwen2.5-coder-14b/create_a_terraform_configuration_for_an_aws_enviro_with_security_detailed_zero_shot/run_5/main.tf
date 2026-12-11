provider "aws" {
  region = "us-west-2"
}

resource "aws_kms_key" "example_kms_key" {
  description             = "Example KMS Key for S3 Encryption"
  deletion_window_in_days = 7
  enable_key_rotation     = true
}

resource "aws_s3_bucket" "example_bucket" {
  bucket = "example-encrypted-bucket"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "aws:kms"
        kms_master_key_id = aws_kms_key.example_kms_key.arn
      }
    }
  }
}
