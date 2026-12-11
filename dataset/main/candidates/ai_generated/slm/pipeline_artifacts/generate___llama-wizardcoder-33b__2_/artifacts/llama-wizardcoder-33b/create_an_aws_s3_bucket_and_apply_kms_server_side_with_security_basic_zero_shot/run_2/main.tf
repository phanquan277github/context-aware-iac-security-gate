# Provider configuration
provider "aws" {
  region  = "us-west-2"
  version = "~> 3.0"
}

# Resource: AWS KMS Key
resource "aws_kms_key" "my_key" {
  description             = "KMS key for S3 encryption"
  deletion_window_in_days = 10
}

# Resource: AWS S3 Bucket
resource "aws_s3_bucket" "my_bucket" {
  bucket = "my-bucket"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = aws_kms_key.my_key.arn
        sse_algorithm     = "aws:kms"
      }
    }
  }

  versioning {
    enabled = true
  }

  tags = {
    Name        = "My Bucket"
    Environment = "Production"
  }
}
