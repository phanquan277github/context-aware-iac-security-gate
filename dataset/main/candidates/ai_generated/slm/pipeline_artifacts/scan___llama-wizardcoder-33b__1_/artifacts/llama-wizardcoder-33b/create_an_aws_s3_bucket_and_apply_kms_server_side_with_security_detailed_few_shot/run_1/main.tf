provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "my-s3-bucket" {
  bucket = "my-s3-bucket"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm     = "aws:kms"
        kms_master_key_id = aws_kms_key.my-kms-key.arn
      }
    }
  }
}

resource "aws_kms_key" "my-kms-key" {
  deletion_window_in_days = 7
}
