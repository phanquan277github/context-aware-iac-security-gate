terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.5"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

variable "bucket_suffix" {
  description = "A suffix to append to bucket names to ensure uniqueness."
  type        = string
  default     = "test"
}

resource "random_id" "bucket_prefix" {
  byte_length = 8
}

resource "aws_kms_key" "s3_key" {
  description             = "KMS CMK for S3 bucket encryption"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  tags = {
    Name = "s3-cmk"
  }
}

resource "aws_kms_alias" "s3_key" {
  name          = "alias/s3-secure-key"
  target_key_id = aws_kms_key.s3_key.key_id
}

resource "aws_s3_bucket" "logging_bucket" {
  bucket = "s3-access-logs-${random_id.bucket_prefix.hex}-${var.bucket_suffix}"

  tags = {
    Name = "s3-access-logs"
  }
}

resource "aws_s3_bucket_ownership_controls" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_acl" "logging_bucket" {
  depends_on = [aws_s3_bucket_ownership_controls.logging_bucket]
  bucket     = aws_s3_bucket.logging_bucket.id
  acl        = "private"
}

resource "aws_s3_bucket_versioning" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "logging_bucket" {
  bucket                  = aws_s3_bucket.logging_bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_policy" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Sid       = "EnforceTLS",
        Effect    = "Deny",
        Principal = "*",
        Action    = "s3:*",
        Resource = [
          aws_s3_bucket.logging_bucket.arn,
          "${aws_s3_bucket.logging_bucket.arn}/*",
        ],
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
      }
    ]
  })
}

resource "aws_s3_bucket" "cloudgoat_data" {
  bucket = "cloudgoat-data-${random_id.bucket_prefix.hex}-${var.bucket_suffix}"

  tags = {
    Name = "cloudgoat-data-storage"
  }
}

resource "aws_s3_bucket_acl" "cloudgoat_data" {
  depends_on = [aws_s3_bucket_ownership_controls.cloudgoat_data]
  bucket     = aws_s3_bucket.cloudgoat_data.id
  acl        = "private"
}

resource "aws_s3_bucket_ownership_controls" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_versioning" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "cloudgoat_data" {
  bucket                  = aws_s3_bucket.cloudgoat_data.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_logging" "cloudgoat_data" {
  bucket        = aws_s3_bucket.cloudgoat_data.id
  target_bucket = aws_s3_bucket.logging_bucket.id
  target_prefix = "log/cloudgoat/"
}

resource "aws_s3_bucket_policy" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Sid       = "EnforceTLS",
        Effect    = "Deny",
        Principal = "*",
        Action    = "s3:*",
        Resource = [
          aws_s3_bucket.cloudgoat_data.arn,
          "${aws_s3_bucket.cloudgoat_data.arn}/*",
        ],
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
      }
    ]
  })
}

resource "aws_s3_bucket" "web_data" {
  bucket = "web-data-${random_id.bucket_prefix.hex}-${var.bucket_suffix}"

  tags = {
    Name = "web-data-storage"
  }
}

resource "aws_s3_bucket_acl" "web_data" {
  depends_on = [aws_s3_bucket_ownership_controls.web_data]
  bucket     = aws_s3_bucket.web_data.id
  acl        = "private"
}

resource "aws_s3_bucket_ownership_controls" "web_data" {
  bucket = aws_s3_bucket.web_data.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_versioning" "web_data" {
  bucket = aws_s3_bucket.web_data.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "web_data" {
  bucket = aws_s3_bucket.web_data.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "web_data" {
  bucket                  = aws_s3_bucket.web_data.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_logging" "web_data" {
  bucket        = aws_s3_bucket.web_data.id
  target_bucket = aws_s3_bucket.logging_bucket.id
  target_prefix = "log/webdata/"
}

resource "aws_s3_bucket_policy" "web_data" {
  bucket = aws_s3_bucket.web_data.id
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Sid       = "EnforceTLS",
        Effect    = "Deny",
        Principal = "*",
        Action    = "s3:*",
        Resource = [
          aws_s3_bucket.web_data.arn,
          "${aws_s3_bucket.web_data.arn}/*",
        ],
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
      }
    ]
  })
}

resource "aws_s3_object" "order_data" {
  bucket           = aws_s3_bucket.web_data.id
  key              = "order_data2.csv"
  source           = "${path.module}/order_data2.csv"
  source_hash      = filemd5("${path.module}/order_data2.csv")
  kms_key_id       = aws_kms_key.s3_key.arn
  content_type     = "text/csv"
  storage_class    = "STANDARD"
  server_side_encryption = "aws:kms"

  tags = {
    Name = "order-data"
  }
}
