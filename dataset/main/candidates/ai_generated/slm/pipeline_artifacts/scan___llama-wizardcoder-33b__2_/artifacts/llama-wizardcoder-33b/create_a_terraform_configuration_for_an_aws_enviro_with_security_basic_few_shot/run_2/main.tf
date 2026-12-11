provider "aws" {
  region = "us-west-2"
}

resource "aws_kms_key" "secure_key" {
  description = "Secure Key"
  deletion_window_in_days = 7
}

resource "aws_s3_bucket" "secure_bucket" {
  bucket = "secure-bucket-name"
}

resource "aws_s3_bucket_server_side_encryption_configuration" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "aws:kms"
      kms_master_key_id = aws_kms_key.secure_key.arn
    }
  }
}
