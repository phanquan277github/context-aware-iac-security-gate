provider "aws" {
  region = var.region
}

variable "region" {
  description = "The AWS region to deploy the resources"
  type        = string
  default     = "us-west-2"
}

variable "bucket_name" {
  description = "The name of the S3 bucket"
  type        = string
  default     = "mybucket"
}

resource "aws_s3_bucket" "my_bucket" {
  bucket = var.bucket_name
  acl    = "private"

  # Enable object lock
  object_lock_enabled = true

  versioning {
    enabled = true
  }

  logging {
    target_bucket = var.logging_bucket_id
    target_prefix = "s3-access-logs/${var.bucket_name}/"
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "aws:kms"
      }
    }
  }

  tags = {
    Name = "MyBucket"
  }
}

resource "aws_s3_bucket_object_lock_configuration" "my_bucket" {
  bucket = aws_s3_bucket.my_bucket.id

  rule {
    default_retention {
      mode = "COMPLIANCE"
      days = 365
    }
  }
}
