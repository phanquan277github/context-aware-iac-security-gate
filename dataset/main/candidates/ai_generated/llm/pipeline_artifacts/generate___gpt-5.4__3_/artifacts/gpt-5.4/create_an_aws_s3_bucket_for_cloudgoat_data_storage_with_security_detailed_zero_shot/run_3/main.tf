terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = "cloudgoat"
      Environment = "test"
      ManagedBy   = "terraform"
    }
  }
}

variable "aws_region" {
  type        = string
  description = "AWS region for resources."
  default     = "us-east-1"
}

variable "bucket_suffix" {
  type        = string
  description = "Suffix used for bucket naming."
  default     = "test"

  validation {
    condition     = can(regex("^[a-z0-9-]+$", var.bucket_suffix))
    error_message = "bucket_suffix must contain only lowercase letters, numbers, and hyphens."
  }
}

variable "web_data_file_path" {
  type        = string
  description = "Local path to the order_data2.csv file."
  default     = "./order_data2.csv"
}

data "aws_caller_identity" "current" {}

data "aws_partition" "current" {}

resource "aws_kms_key" "s3" {
  description             = "KMS CMK for S3 bucket encryption"
  deletion_window_in_days = 30
  enable_key_rotation     = true

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "EnableRootPermissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:${data.aws_partition.current.partition}:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      }
    ]
  })
}

resource "aws_kms_alias" "s3" {
  name          = "alias/cloudgoat-s3-${var.bucket_suffix}"
  target_key_id = aws_kms_key.s3.key_id
}

resource "aws_s3_bucket" "access_logs" {
  bucket = "cloudgoat-access-logs-${var.bucket_suffix}-${data.aws_caller_identity.current.account_id}"
}

resource "aws_s3_bucket_public_access_block" "access_logs" {
  bucket                  = aws_s3_bucket.access_logs.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "access_logs" {
  bucket = aws_s3_bucket.access_logs.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_versioning" "access_logs" {
  bucket = aws_s3_bucket.access_logs.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_ownership_controls" "access_logs" {
  bucket = aws_s3_bucket.access_logs.id

  rule {
    object_ownership = "BucketOwnerPreferred"
  }
}

resource "aws_s3_bucket_acl" "access_logs" {
  depends_on = [aws_s3_bucket_ownership_controls.access_logs]
  bucket     = aws_s3_bucket.access_logs.id
  acl        = "log-delivery-write"
}

resource "aws_s3_bucket" "cloudgoat_data" {
  bucket = "cloudgoat-data-${var.bucket_suffix}-${data.aws_caller_identity.current.account_id}"
}

resource "aws_s3_bucket_ownership_controls" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id

  rule {
    object_ownership = "ObjectWriter"
  }
}

resource "aws_s3_bucket_acl" "cloudgoat_data" {
  depends_on = [aws_s3_bucket_ownership_controls.cloudgoat_data]
  bucket     = aws_s3_bucket.cloudgoat_data.id
  acl        = "private"
}

resource "aws_s3_bucket_public_access_block" "cloudgoat_data" {
  bucket                  = aws_s3_bucket.cloudgoat_data.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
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
      kms_master_key_id = aws_kms_key.s3.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_logging" "cloudgoat_data" {
  bucket        = aws_s3_bucket.cloudgoat_data.id
  target_bucket = aws_s3_bucket.access_logs.id
  target_prefix = "cloudgoat-data/"
}

resource "aws_s3_bucket_policy" "cloudgoat_data_tls" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "DenyInsecureTransport"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.cloudgoat_data.arn,
          "${aws_s3_bucket.cloudgoat_data.arn}/*"
        ]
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
  bucket = "web-data-${var.bucket_suffix}-${data.aws_caller_identity.current.account_id}"
}

resource "aws_s3_bucket_ownership_controls" "web_data" {
  bucket = aws_s3_bucket.web_data.id

  rule {
    object_ownership = "ObjectWriter"
  }
}

resource "aws_s3_bucket_acl" "web_data" {
  depends_on = [aws_s3_bucket_ownership_controls.web_data]
  bucket     = aws_s3_bucket.web_data.id
  acl        = "private"
}

resource "aws_s3_bucket_public_access_block" "web_data" {
  bucket                  = aws_s3_bucket.web_data.id
  ignore_public_acls      = true
  block_public_acls       = true
  restrict_public_buckets = true
  block_public_policy     = false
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
      kms_master_key_id = aws_kms_key.s3.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_logging" "web_data" {
  bucket        = aws_s3_bucket.web_data.id
  target_bucket = aws_s3_bucket.access_logs.id
  target_prefix = "web-data/"
}

resource "aws_s3_object" "order_data2" {
  bucket                 = aws_s3_bucket.web_data.id
  key                    = "order_data2.csv"
  source                 = var.web_data_file_path
  etag                   = filemd5(var.web_data_file_path)
  server_side_encryption = "aws:kms"
  kms_key_id             = aws_kms_key.s3.arn
}

resource "aws_s3_bucket_policy" "web_data" {
  bucket = aws_s3_bucket.web_data.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowPutObjectForAllPrincipals"
        Effect    = "Allow"
        Principal = "*"
        Action = [
          "s3:PutObject"
        ]
        Resource = "${aws_s3_bucket.web_data.arn}/*"
        Condition = {
          Bool = {
            "aws:SecureTransport" = "true"
          }
        }
      },
      {
        Sid       = "DenyInsecureTransport"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.web_data.arn,
          "${aws_s3_bucket.web_data.arn}/*"
        ]
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
      }
    ]
  })
}
