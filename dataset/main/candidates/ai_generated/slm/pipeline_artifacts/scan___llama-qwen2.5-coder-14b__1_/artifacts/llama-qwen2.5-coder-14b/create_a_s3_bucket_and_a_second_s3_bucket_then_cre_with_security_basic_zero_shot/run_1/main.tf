provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "primary_bucket" {
  bucket = "primary-bucket-${random_string.suffix.result}"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  logging {
    target_bucket = aws_s3_bucket.log_bucket.bucket
    target_prefix = "log/"
  }

  versioning {
    enabled = true
  }

  tags = {
    Name = "primary_bucket"
  }
}

resource "aws_s3_bucket" "log_bucket" {
  bucket = "log-bucket-${random_string.suffix.result}"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  block_public_access {
    block_public_acls       = true
    block_public_policy     = true
    ignore_public_acls      = true
    restrict_public_buckets = true
  }

  versioning {
    enabled = true
  }

  tags = {
    Name = "log_bucket"
  }
}

resource "random_string" "suffix" {
  length  = 8
  special = false
}
