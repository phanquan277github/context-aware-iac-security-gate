provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "mybucket" {
  bucket        = "mybucket"
  acl           = "private"
  object_lock_enabled = true

  versioning {
    enabled = true
  }

  logging {
    target_bucket = "mybucket-logs"
    target_prefix = "log/"
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "aws:kms"
        kms_master_key_id = aws_kms_key.mybucket_kms.key_id
      }
    }
  }

  public_access_block {
    block_public_acls       = true
    block_public_policy     = true
    ignore_public_acls      = true
    restrict_public_buckets = true
  }

  tags = {
    Name        = "MyBucket"
    Environment = "production"
  }
}

resource "aws_s3_bucket_object_lock_configuration" "mybucket_lock_config" {
  bucket = aws_s3_bucket.mybucket.id

  rule {
    default_retention {
      mode = "COMPLIANCE"
      days = 365
    }
  }
}

resource "aws_kms_key" "mybucket_kms" {
  description = "KMS key for mybucket"
  enable_key_rotation = true

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowRootAndServicePrincipal"
        Effect    = "Allow"
        Principal = {
          AWS = "*"
        }
        Action    = "kms:*"
        Resource  = "*"
      }
    ]
  })
}
