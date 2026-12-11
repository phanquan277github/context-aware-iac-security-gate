provider "aws" {
  region = "us-west-2"
}

resource "aws_kms_key" "example" {
  description             = "KMS key"
  deletion_window_in_days = 10
}

resource "aws_s3_bucket" "example" {
  bucket = "your-unique-bucket-name"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = aws_kms_key.example.arn
        sse_algorithm     = "aws:kms"
      }
    }
  }

  versioning {
    enabled = true
  }

  tags = {
    Environment = "Dev"
  }
}
