provider "aws" {
  region = "us-west-2"
}

resource "aws_kms_key" "s3_key" {
  description = "Key for S3 bucket encryption"
  is_enabled  = true
}

resource "aws_s3_bucket" "test_bucket" {
  bucket = "test-bucket-with-kms-encryption"
  acl    = "private"
  versioning {
    enabled = true
  }
  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm     = "aws:kms"
        kms_master_key_id = aws_kms_key.s3_key.arn
      }
    }
  }
}
