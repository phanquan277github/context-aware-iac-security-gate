provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "test_bucket" {
  bucket        = "test-bucket"
  acl           = "private"
  force_destroy = false
  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }
  public_access_block {
    block_public_acls       = true
    block_public_policy     = true
    ignore_public_acls      = true
    restrict_public_buckets = true
  }
  versioning {
    enabled = true
  }
  logging {
    target_bucket = "test-bucket-logs"
    target_prefix = "log/"
  }
}

resource "aws_s3_bucket" "test_bucket_logs" {
  bucket        = "test-bucket-logs"
  acl           = "log-delivery-write"
  force_destroy = false
  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }
  public_access_block {
    block_public_acls       = true
    block_public_policy     = true
    ignore_public_acls      = true
    restrict_public_buckets = true
  }
}
