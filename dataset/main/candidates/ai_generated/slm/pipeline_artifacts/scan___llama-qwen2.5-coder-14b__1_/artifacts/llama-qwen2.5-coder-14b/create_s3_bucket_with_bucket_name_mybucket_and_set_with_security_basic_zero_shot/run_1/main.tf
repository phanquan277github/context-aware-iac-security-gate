provider "aws" {
  version = ">= 4.0"
  region  = "us-west-2"
}

resource "aws_s3_bucket" "mybucket" {
  bucket = "mybucket"
  acl    = "private"

  bucket_ownership_controls {
    rule {
      object_lock_enabled = true
    }
  }

  versioning {
    enabled = true
  }

  logging {
    target_bucket = aws_s3_bucket_logging_bucket.id
    target_prefix = "log/"
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  tags = {
    Name        = "MyBucket"
    Environment = "Production"
  }
}

resource "aws_s3_bucket" "logging_bucket" {
  bucket = "mybucket-logging-bucket"
  acl    = "log-delivery-write"
}

resource "aws_s3_bucket_acl" "mybucket_acl" {
  bucket = aws_s3_bucket.mybucket.id
  acl    = "private"
}
