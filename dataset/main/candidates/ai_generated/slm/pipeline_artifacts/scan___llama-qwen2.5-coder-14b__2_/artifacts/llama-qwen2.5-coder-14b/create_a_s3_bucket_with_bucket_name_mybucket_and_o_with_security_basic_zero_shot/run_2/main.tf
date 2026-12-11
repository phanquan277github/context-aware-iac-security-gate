provider "aws" {
  region = "us-west-2"  # Specify your desired AWS region
}

resource "aws_s3_bucket" "mybucket" {
  bucket = "mybucket"
  acl    = "private"

  versioning {
    enabled = true
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  object_lock_configuration {
    object_lock_enabled = true
    rule {
      default_retention {
        mode = "COMPLIANCE"
        days = 30
      }
    }
  }

  logging {
    target_bucket = "mybucket-logs"
    target_prefix = "mybucket-logs/"
  }

  tags = {
    Name = "MyBucket"
    Environment = "production"
  }

  # Ensure the bucket is not publicly accessible
  block_public_acls       = true
  block_public_policy    = true
  ignore_public_acls     = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket" "mybucket_logs" {
  bucket = "mybucket-logs"
  acl    = "log-delivery-write"

  logging {
    target_bucket = "mybucket-logs"
    target_prefix = "mybucket-logs/"
  }

  versioning {
    enabled = true
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  tags = {
    Name = "MyBucketLogs"
    Environment = "production"
  }

  block_public_acls       = true
  block_public_policy    = true
  ignore_public_acls     = true
  restrict_public_buckets = true
}
