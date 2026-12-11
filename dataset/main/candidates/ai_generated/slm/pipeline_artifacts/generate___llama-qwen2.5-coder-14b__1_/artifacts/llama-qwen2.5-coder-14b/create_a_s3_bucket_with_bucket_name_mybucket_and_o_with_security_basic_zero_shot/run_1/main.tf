provider "aws" {
  version = "~> 4.0"
  region  = "us-west-2"
}

resource "aws_s3_bucket" "mybucket" {
  bucket        = "mybucket"
  acl           = "private"
  force_destroy = true

  versioning {
    enabled = true
  }

  object_lock_configuration {
    object_lock_enabled = true
  }

  logging {
    target_bucket = "mybucket-logs"
    target_prefix = "log/"
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }
}

resource "aws_s3_bucket" "mybucket_logs" {
  bucket        = "mybucket-logs"
  acl           = "log-delivery-write"
  force_destroy = true

  logging {
    target_bucket = "mybucket-logs"
    target_prefix = "log/"
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }
}
