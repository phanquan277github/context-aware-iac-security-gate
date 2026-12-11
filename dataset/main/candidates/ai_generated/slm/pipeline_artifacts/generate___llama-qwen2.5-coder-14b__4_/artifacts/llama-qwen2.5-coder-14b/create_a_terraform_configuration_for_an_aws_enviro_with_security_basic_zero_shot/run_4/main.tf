provider "aws" {
  region = "us-west-2"
}

resource "aws_kms_key" "example_key" {
  description             = "Custom KMS key for S3 bucket encryption"
  deletion_window_in_days = 30
  enable_key_rotation     = true
  tags = {
    Name = "example-key"
    Environment = "production"
  }
}

resource "aws_s3_bucket" "example_bucket" {
  bucket = "example-secure-bucket"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "aws:kms"
        kms_master_key_id = aws_kms_key.example_key.arn
      }
    }
  }

  versioning {
    enabled = true
  }

  logging {
    target_bucket = "example-log-bucket"
    target_prefix = "example-bucket-logs/"
  }

  tags = {
    Name = "example-bucket"
    Environment = "production"
  }
}
