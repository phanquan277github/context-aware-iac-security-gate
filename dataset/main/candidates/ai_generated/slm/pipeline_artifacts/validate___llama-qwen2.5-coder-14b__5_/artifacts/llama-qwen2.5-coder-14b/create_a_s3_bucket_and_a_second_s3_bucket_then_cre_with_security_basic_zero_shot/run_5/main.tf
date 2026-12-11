provider "aws" {
  version = "~> 4.0"
  region  = "us-west-2"
}

# Ensure provider is configured before creating resources
terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 4.0"
    }
  }
}

resource "aws_s3_bucket" "main_bucket" {
  bucket = "my-main-bucket-${random_string.suffix.result}"
  acl    = "private"

  # Enable versioning
  versioning {
    enabled = true
  }

  # Enable logging
  logging {
    target_bucket = aws_s3_bucket.log_bucket.bucket
    target_prefix = "log/"
  }

  # Enable server-side encryption with AWS-managed KMS key
  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  # Enable block public access
  bucket_public_access_block {
    block_public_acls       = true
    ignore_public_acls      = true
    block_public_policy     = true
    restrict_public_buckets = true
  }

  tags = {
    Name        = "Main Bucket"
    Environment = "production"
  }
}

resource "aws_s3_bucket" "log_bucket" {
  bucket = "my-log-bucket-${random_string.suffix.result}"
  acl    = "log-delivery-write"

  # Enable server-side encryption with AWS-managed KMS key
  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  # Enable block public access
  bucket_public_access_block {
    block_public_acls       = true
    ignore_public_acls      = true
    block_public_policy     = true
    restrict_public_buckets = true
  }

  tags = {
    Name        = "Log Bucket"
    Environment = "production"
  }
}

resource "random_string" "suffix" {
  length  = 8
  special = false
}
