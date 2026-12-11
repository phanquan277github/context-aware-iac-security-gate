# Provider configuration
provider "aws" {
  region = "<|region|>"
}

# KMS key resource
resource "aws_kms_key" "my_key" {
  description = "My key"
  enable_key_rotation = true
  region = "<|region|>"
}

# KMS key alias
resource "aws_kms_alias" "my_key_alias" {
  name          = "<|kms_alias|>"
  target_key_id = aws_kms_key.my_key.key_id
  region = "<|region|>"
}

# S3 bucket resource
resource "aws_s3_bucket" "my_bucket" {
  bucket = "<|s3_name|>"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = aws_kms_key.my_key.arn
        sse_algorithm     = "aws:kms"
      }
    }
  }

  logging {
    target_bucket = "<|log_bucket|>"
    target_prefix = "log/"
  }

  versioning {
    enabled = true
  }

  lifecycle_rule {
    enabled = true
    expiration {
      days = 365
    }
  }
}
