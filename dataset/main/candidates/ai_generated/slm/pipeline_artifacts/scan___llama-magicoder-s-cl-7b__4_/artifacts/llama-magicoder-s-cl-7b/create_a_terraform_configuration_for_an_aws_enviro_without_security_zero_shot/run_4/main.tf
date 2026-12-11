provider "aws" {
  version = ">=5.0"
}

resource "aws_kms_key" "bucket_key" {
  description             = "This KMS key is for server-side encryption of our S3 bucket."
  deletion_window_in_days = 30
}

resource "aws_s3_bucket" "bucket" {
  bucket = "my-bucket"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "aws:kms"
        kms_master_key_id = aws_kms_key.bucket_key.key_id
      }
    }
  }

  depends_on = [aws_kms_key.bucket_key]
}
