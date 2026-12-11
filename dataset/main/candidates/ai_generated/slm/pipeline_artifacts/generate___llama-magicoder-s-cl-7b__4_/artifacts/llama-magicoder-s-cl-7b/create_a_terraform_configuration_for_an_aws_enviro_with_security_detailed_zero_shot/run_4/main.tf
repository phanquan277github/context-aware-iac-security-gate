provider "aws" {
  region  = "us-east-1"
  version = "~> 5.0"
}

resource "aws_kms_key" "this" {
  description             = "My Key"
  deletion_window_in_days = 7
}

resource "aws_s3_bucket" "this" {
  bucket = "my-bucket"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = aws_kms_key.this.arn
        sse_algorithm     = "aws:kms"
      }
    }
  }
}
