provider "aws" {
  region = "us-east-1"
}

resource "aws_kms_key" "my_kms_key" {
  description = "My KMS key"
  deletion_window_in_days = 30
}

resource "aws_s3_bucket" "my_s3_bucket" {
  bucket = "my-s3-bucket"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = aws_kms_key.my_kms_key.arn
        sse_algorithm     = "aws:kms"
      }
    }
  }
}
