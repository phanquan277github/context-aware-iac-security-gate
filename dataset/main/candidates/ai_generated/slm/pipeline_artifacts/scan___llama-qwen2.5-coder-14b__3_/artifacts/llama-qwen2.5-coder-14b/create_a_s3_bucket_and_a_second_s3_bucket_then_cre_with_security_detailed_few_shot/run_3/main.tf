provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "data_bucket" {
  bucket = "my-data-bucket"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "aws:kms"
        kms_master_key_id = aws_kms_key.data_bucket_kms.arn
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

  access_log_bucket = aws_s3_bucket.log_bucket.bucket
  access_log_prefix = "log/"

  public_access_block {
    block_public_acls       = true
    block_public_policy      = true
    ignore_public_acls     = true
    restrict_public_buckets  = true
  }
}

resource "aws_s3_bucket" "log_bucket" {
  bucket = "my-log-bucket"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "aws:kms"
        kms_master_key_id = aws_kms_key.log_bucket_kms.arn
      }
    }
  }

  versioning {
    enabled = true
  }

  public_access_block {
    block_public_acls       = true
    block_public_policy      = true
    ignore_public_acls     = true
    restrict_public_buckets  = true
  }
}

resource "aws_kms_key" "data_bucket_kms" {
  description = "KMS key for data bucket"
  enable_key_rotation = true
}

resource "aws_kms_key" "log_bucket_kms" {
  description = "KMS key for log bucket"
  enable_key_rotation = true
}
