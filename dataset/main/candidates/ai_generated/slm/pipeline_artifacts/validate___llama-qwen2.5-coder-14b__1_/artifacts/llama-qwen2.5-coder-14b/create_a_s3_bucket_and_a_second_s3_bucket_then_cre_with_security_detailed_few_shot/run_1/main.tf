provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "primary_bucket" {
  bucket = "my-primary-bucket"
  acl    = "private"

  logging {
    target_bucket = aws_s3_bucket.logging_bucket.bucket
    target_prefix = "log/"
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "aws:kms"
        kms_master_key_id = aws_kms_key.s3_kms_key.arn
      }
    }
  }

  versioning {
    enabled = true
  }

  lifecycle {
    ignore_changes = [logging]
  }
}

resource "aws_s3_bucket" "logging_bucket" {
  bucket = "my-logging-bucket"
  acl    = "log-delivery-write"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "aws:kms"
        kms_master_key_id = aws_kms_key.s3_kms_key.arn
      }
    }
  }

  versioning {
    enabled = true
  }
}

resource "aws_kms_key" "s3_kms_key" {
  description = "KMS key for S3 bucket encryption"
  enable_key_rotation = true

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid = "Enable IAM User Permissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action = "kms:*"
        Resource = "*"
      }
    ]
  })
}

data "aws_caller_identity" "current" {}
