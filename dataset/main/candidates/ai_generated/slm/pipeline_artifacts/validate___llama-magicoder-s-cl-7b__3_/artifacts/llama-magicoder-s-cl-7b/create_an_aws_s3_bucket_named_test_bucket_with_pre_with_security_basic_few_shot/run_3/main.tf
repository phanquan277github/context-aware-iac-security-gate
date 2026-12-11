provider "aws" {
  access_key = "YOUR_ACCESS_KEY"
  secret_key = "YOUR_SECRET_KEY"
  region     = "YOUR_REGION"
}

resource "aws_s3_bucket" "secure_bucket" {
  bucket = "test-bucket"

  # Enable versioning
  versioning {
    enabled = true
  }

  # Enable encryption at rest and in transit
  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = "YOUR_KMS_KEY_ID"
        sse_algorithm     = "aws:kms"
      }
    }
  }

  # Enable public access block
  public_access_block_configuration {
    block_public_acls       = true
    block_public_policies   = true
    ignore_public_acls      = true
    restrict_public_buckets = true
  }

  # Enable encryption at rest and in transit
  lifecycle_rule {
    id                             = "DeleteOldVersions"
    enabled                        = true
    abort_incomplete_multipart_uploads_days = 7
    expiration {
      days = 30
    }
  }

  # Enable logging
  logging {
    target_bucket = "YOUR_LOGGING_BUCKET"
    target_prefix = "s3-logs/test-bucket/"
  }
}
