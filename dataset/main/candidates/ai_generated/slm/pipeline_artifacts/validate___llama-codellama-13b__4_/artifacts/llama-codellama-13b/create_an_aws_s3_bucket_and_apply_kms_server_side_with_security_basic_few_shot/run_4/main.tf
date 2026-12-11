# AWS provider configuration
provider "aws" {
  region = "us-east-1"
}

# KMS key resource
resource "aws_kms_key" "mykey" {
  description = "Sample KMS key for S3 bucket encryption"
}

# S3 bucket resource with KMS encryption
resource "aws_s3_bucket" "mybucket" {
  bucket = "mybucket"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm     = "aws:kms"
        kms_master_key_id = aws_kms_key.mykey.arn
      }
    }
  }
}
