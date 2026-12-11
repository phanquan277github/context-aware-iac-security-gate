provider "aws" {
  region = "us-west-2"
}

resource "aws_kms_key" "s3_kms_key" {
  description = "KMS Key for S3 bucket"
  deletion_window_in_days = 7
  enable_key_rotation = true
}

resource "aws_s3_bucket" "example_bucket" {
  bucket = "your-unique-bucket-name"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = aws_kms_key.s3_kms_key.arn
        sse_algorithm     = "aws:kms"
      }
    }
  }

  versioning {
    enabled = true
  }
}
