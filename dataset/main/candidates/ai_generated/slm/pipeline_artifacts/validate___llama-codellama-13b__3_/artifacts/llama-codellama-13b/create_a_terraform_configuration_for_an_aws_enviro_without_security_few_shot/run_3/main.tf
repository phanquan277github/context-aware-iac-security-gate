provider "aws" {
  region = "us-east-1"
}

resource "aws_kms_key" "main" {
  description = "Example KMS key"
  deletion_window_in_days = 7
}

resource "aws_s3_bucket" "main" {
  bucket = "example-bucket"
}

resource "aws_s3_bucket_server_side_encryption_configuration" "main" {
  bucket = aws_s3_bucket.main.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.main.arn
      sse_algorithm     = "aws:kms"
    }
  }
}
