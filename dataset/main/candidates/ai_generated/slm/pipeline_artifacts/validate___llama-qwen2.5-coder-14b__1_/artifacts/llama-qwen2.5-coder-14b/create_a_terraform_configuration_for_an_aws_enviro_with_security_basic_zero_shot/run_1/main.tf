provider "aws" {
  region = "us-west-2"
}

resource "aws_kms_key" "example_key" {
  description           = "Example KMS Key for S3 Encryption"
  deletion_window_in_days = 30
  enable_key_rotation   = true
  tags = {
    Name = "ExampleKMSKey"
  }
}

resource "aws_s3_bucket" "example_bucket" {
  bucket = "example-unique-bucket-name"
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
    target_bucket = "example-logs-bucket"
    target_prefix = "logs/example-bucket/"
  }

  tags = {
    Name = "ExampleS3Bucket"
  }
}
