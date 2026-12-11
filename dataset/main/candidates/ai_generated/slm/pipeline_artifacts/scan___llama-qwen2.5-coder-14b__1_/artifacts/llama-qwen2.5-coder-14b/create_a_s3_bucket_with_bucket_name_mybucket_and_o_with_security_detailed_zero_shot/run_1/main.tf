provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "mybucket" {
  bucket = "mybucket"
  acl    = "private"

  object_lock_enabled = true

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  versioning {
    enabled = true
  }

  logging {
    target_bucket = "mybucket-logs"
    target_prefix = "log/"
  }

  tags = {
    Name = "mybucket"
  }
}

resource "aws_s3_bucket_object_lock_configuration" "mybucket" {
  bucket = aws_s3_bucket.mybucket.id

  object_lock_enabled_for_bucket = true

  rule {
    default_retention {
      mode = "COMPLIANCE"
      days = 365
    }
  }
}
