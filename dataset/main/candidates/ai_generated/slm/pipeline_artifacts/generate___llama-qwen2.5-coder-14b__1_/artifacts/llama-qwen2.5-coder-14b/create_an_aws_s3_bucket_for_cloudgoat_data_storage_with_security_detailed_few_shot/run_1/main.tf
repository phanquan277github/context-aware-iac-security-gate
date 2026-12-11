provider "aws" {
  region = "us-west-2"
}

variable "bucket_suffix" {
  description = "Suffix to append to the S3 bucket names"
  default     = "test"
}

resource "aws_s3_bucket" "cloudgoat_data_storage" {
  bucket = "cloudgoat-data-${var.bucket_suffix}"
  acl    = "private"

  ownership_controls {
    rule {
      object_ownership = "BucketOwnerPreferred"
    }
  }

  versioning {
    enabled = true
  }

  logging {
    target_bucket = "cloudgoat-logs-${var.bucket_suffix}"
    target_prefix = "cloudgoat-data-logs/"
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "aws:kms"
        kms_master_key_id = aws_kms_key.cloudgoat_kms_key.arn
      }
    }
  }

  public_access_block {
    ignore_public_acls               = true
    block_public_acls                = true
    restrict_public_buckets          = true
    block_public_policy              = true
  }
}

resource "aws_kms_key" "cloudgoat_kms_key" {
  description             = "KMS key for CloudGoat data storage"
  deletion_window_in_days = 10
  enable_key_rotation     = true

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowS3Access"
        Effect    = "Allow"
        Principal = "*"
        Action    = "kms:Encrypt/Decrypt"
        Resource  = "*"
        Condition = {
          StringEquals = {
            "aws:s3:source-account" = data.aws_caller_identity.current.account_id
          }
        }
      }
    ]
  })
}

resource "aws_s3_bucket" "web_data_storage" {
  bucket = "web-data-${var.bucket_suffix}"
  acl    = "public-read"

  ownership_controls {
    rule {
      object_ownership = "BucketOwnerPreferred"
    }
  }

  versioning {
    enabled = true
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "aws:kms"
        kms_master_key_id = aws_kms_key.web_data_kms_key.arn
      }
    }
  }

  public_access_block {
    ignore_public_acls               = true
    block_public_acls                = true
    restrict_public_buckets          = true
    block_public_policy              = true
  }
}

resource "aws_kms_key" "web_data_kms_key" {
  description             = "KMS key for web data storage"
  deletion_window_in_days = 10
  enable_key_rotation     = true

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowS3Access"
        Effect    = "Allow"
        Principal = "*"
        Action    = "kms:Encrypt/Decrypt"
        Resource  = "*"
        Condition = {
          StringEquals = {
            "aws:s3:source-account" = data.aws_caller_identity.current.account_id
          }
        }
      }
    ]
  })
}

resource "aws_s3_object" "order_data2_csv" {
  bucket = aws_s3_bucket.web_data_storage.bucket
  key    = "order_data2.csv"
  source = "path/to/local/order_data2.csv"
}

resource "aws_s3_bucket_policy" "web_data_bucket_policy" {
  bucket = aws_s3_bucket.web_data_storage.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect    = "Allow"
        Principal = "*"
        Action    = "s3:PutObject"
        Resource  = [
          "${aws_s3_bucket.web_data_storage.arn}/*"
        ]
      }
    ]
  })
}
