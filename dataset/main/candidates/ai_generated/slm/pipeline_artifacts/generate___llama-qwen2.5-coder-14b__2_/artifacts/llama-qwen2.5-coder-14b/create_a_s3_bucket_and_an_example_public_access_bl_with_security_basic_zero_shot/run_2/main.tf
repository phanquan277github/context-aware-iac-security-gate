provider "aws" {
  version = "~> 4.0"
  region  = "us-west-2"
}

resource "aws_s3_bucket" "example_bucket" {
  bucket = "example-secure-bucket-${random_string.randstr.result}"
  acl    = "private"

  # Enable versioning for data protection
  versioning {
    enabled = true
  }

  # Enable server-side encryption with AWS KMS-managed keys
  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "aws:kms"
      }
    }
  }
}

resource "aws_s3_bucket_public_access_block" "example_bucket_public_access_block" {
  bucket = aws_s3_bucket.example_bucket.id

  # Disable public access to the S3 bucket
  block_public_acls       = true
  block_public_policy    = true
  ignore_public_acls     = true
  restrict_public_buckets = true
}

resource "random_string" "randstr" {
  length  = 8
  special = false
}
