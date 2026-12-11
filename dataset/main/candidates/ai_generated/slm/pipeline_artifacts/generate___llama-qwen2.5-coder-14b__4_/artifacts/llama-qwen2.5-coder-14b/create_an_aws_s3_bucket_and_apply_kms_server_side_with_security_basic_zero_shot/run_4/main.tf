provider "aws" {
  version = "~> 4.0"
  region  = "us-west-2"
}

resource "aws_kms_key" "example_kms_key" {
  description             = "Example KMS key for S3 bucket encryption"
  deletion_window_in_days = 10
  enable_key_rotation     = true
}

resource "aws_s3_bucket" "example_bucket" {
  bucket = "example-secure-bucket-${var.environment}"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "aws:kms"
        kms_master_key_id = aws_kms_key.example_kms_key.arn
      }
    }
  }

  versioning {
    enabled = true
  }

  logging {
    target_bucket = aws_s3_bucket.example_log_bucket.bucket
    target_prefix = "log/"
  }

  tags = {
    Environment = var.environment
    Project     = "secure-s3-bucket"
  }
}

resource "aws_s3_bucket" "example_log_bucket" {
  bucket = "example-log-bucket-${var.environment}"
  acl    = "log-delivery-write"

  versioning {
    enabled = true
  }

  tags = {
    Environment = var.environment
    Project     = "secure-s3-bucket"
  }
}

variable "environment" {
  description = "The environment name (e.g., dev, staging, prod)"
  type        = string
}
