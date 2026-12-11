provider "aws" {
  region = "us-west-2"
  version = "~> 5.0"
}

resource "aws_kms_key" "example" {
  description = "KMS key"
  is_enabled  = true
}

resource "aws_s3_bucket" "example" {
  bucket = "my-tf-test-bucket"
  acl    = "private"
  versioning {
    enabled = true
  }
  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = aws_kms_key.example.arn
        sse_algorithm     = "aws:kms"
      }
    }
  }
}
