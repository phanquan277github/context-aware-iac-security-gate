provider "aws" {
  version = "~> 3.0"
  region  = "us-west-2"
}

resource "aws_s3_bucket" "mybucket" {
  bucket = "mybucket"
  acl    = "private"

  # Enable versioning for S3 bucket
  versioning {
    enabled = true
  }

  # Enable server-side encryption with AWS KMS
  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "aws:kms"
        kms_master_key_id = aws_kms_key.mybucket_key.arn
      }
    }
  }

  # Enable object lock
  object_lock_enabled_for_bucket = true

  # Enable logging
  logging {
    target_bucket = aws_s3_bucket.logging_bucket.bucket
    target_prefix = "log/"
  }

  # Enable block public access
  block_public_access {
    block_public_acls       = true
    ignore_public_acls      = true
    block_public_policy     = true
    restrict_public_buckets = true
  }

  tags = {
    Name        = "MyBucket"
    Environment = "Production"
  }
}

resource "aws_s3_bucket" "logging_bucket" {
  bucket = "${aws_s3_bucket.mybucket.bucket}-log"
  acl    = "log-delivery-write"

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

  block_public_access {
    block_public_acls       = true
    ignore_public_acls      = true
    block_public_policy     = true
    restrict_public_buckets = true
  }
}

resource "aws_kms_key" "mybucket_key" {
  description             = "KMS key for mybucket"
  deletion_window_in_days = 10
  enable_key_rotation     = true

  tags = {
    Name        = "MyBucketKMSKey"
    Environment = "Production"
  }
}

resource "aws_s3_bucket_object_lock_configuration" "mybucket_lock_config" {
  bucket = aws_s3_bucket.mybucket.bucket

  object_lock_enabled = true

  rule {
    default_retention {
      mode  = "COMPLIANCE"
      days  = 365
    }
  }
}
