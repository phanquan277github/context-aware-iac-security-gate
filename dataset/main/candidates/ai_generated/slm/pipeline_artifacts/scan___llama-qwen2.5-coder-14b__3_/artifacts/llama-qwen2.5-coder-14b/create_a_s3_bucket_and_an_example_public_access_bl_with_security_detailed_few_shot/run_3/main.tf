provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "example_bucket" {
  bucket = "example-secure-bucket"
  acl    = "private"

  logging {
    target_bucket = "example-log-bucket"
    target_prefix = "log/"
  }

  versioning {
    enabled = true
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "aws:kms"
        kms_master_key_id = aws_kms_key.example_kms.arn
      }
    }
  }

  replication_configuration {
    role = aws_iam_role.example_replication_role.arn

    rules {
      id = "replication-rule"

      destination {
        bucket = aws_s3_bucket.example_bucket_replica.arn
        region = "us-east-1"
      }
    }
  }
}

resource "aws_kms_key" "example_kms" {
  description             = "Example KMS key for S3 bucket encryption"
  deletion_window_in_days = 7
  enable_key_rotation     = true
}

resource "aws_s3_bucket" "example_bucket_replica" {
  bucket = "example-secure-bucket-replica"
  acl    = "private"

  versioning {
    enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "example_bucket_public_access_block" {
  bucket = aws_s3_bucket.example_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
