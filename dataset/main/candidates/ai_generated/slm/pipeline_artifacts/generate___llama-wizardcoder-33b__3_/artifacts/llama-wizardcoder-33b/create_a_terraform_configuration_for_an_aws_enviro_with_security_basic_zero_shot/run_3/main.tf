provider "aws" {
  region = "us-east-1"
}

resource "aws_kms_key" "example" {
  description             = "KMS key for S3 bucket"
  deletion_window_in_days = 7
}

resource "aws_s3_bucket" "example" {
  bucket = "example-s3-bucket"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = aws_kms_key.example.arn
        sse_algorithm     = "aws:kms"
      }
    }
  }
}
