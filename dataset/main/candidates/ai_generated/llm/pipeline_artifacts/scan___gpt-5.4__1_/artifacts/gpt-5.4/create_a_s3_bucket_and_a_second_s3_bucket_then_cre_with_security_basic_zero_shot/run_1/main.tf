terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

data "aws_caller_identity" "current" {}

data "aws_region" "current" {}

locals {
  common_tags = {
    Name        = "secure-s3-logging-example"
    Environment = "dev"
    ManagedBy   = "terraform"
  }
}

resource "aws_kms_key" "s3" {
  description             = "KMS key for S3 bucket encryption"
  deletion_window_in_days = 30
  enable_key_rotation     = true

  tags = merge(local.common_tags, {
    Name = "s3-cmk"
  })
}

resource "aws_kms_alias" "s3" {
  name          = "alias/secure-s3-logging-example"
  target_key_id = aws_kms_key.s3.key_id
}

resource "aws_s3_bucket" "log_destination" {
  bucket = "secure-s3-log-destination-${data.aws_caller_identity.current.account_id}-${data.aws_region.current.name}"

  tags = merge(local.common_tags, {
    Name = "log-destination-bucket"
  })
}

resource "aws_s3_bucket_public_access_block" "log_destination" {
  bucket = aws_s3_bucket.log_destination.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "log_destination" {
  bucket = aws_s3_bucket.log_destination.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "log_destination" {
  bucket = aws_s3_bucket.log_destination.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_ownership_controls" "log_destination" {
  bucket = aws_s3_bucket.log_destination.id

  rule {
    object_ownership = "BucketOwnerPreferred"
  }
}

resource "aws_s3_bucket_policy" "log_destination" {
  bucket = aws_s3_bucket.log_destination.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      # Allow S3 logging service to write access logs only to the required prefix.
      {
        Sid    = "AllowS3ServerAccessLogsWrite"
        Effect = "Allow"
        Principal = {
          Service = "logging.s3.amazonaws.com"
        }
        Action   = "s3:PutObject"
        Resource = "${aws_s3_bucket.log_destination.arn}/log/*"
        Condition = {
          ArnLike = {
            "aws:SourceArn" = aws_s3_bucket.source.arn
          }
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
        }
      },
      # Allow the logging service to read bucket ACL for log delivery validation.
      {
        Sid    = "AllowS3ServerAccessLogsAclCheck"
        Effect = "Allow"
        Principal = {
          Service = "logging.s3.amazonaws.com"
        }
        Action   = "s3:GetBucketAcl"
        Resource = aws_s3_bucket.log_destination.arn
        Condition = {
          ArnLike = {
            "aws:SourceArn" = aws_s3_bucket.source.arn
          }
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
        }
      }
    ]
  })

  depends_on = [
    aws_s3_bucket_public_access_block.log_destination
  ]
}

resource "aws_s3_bucket" "source" {
  bucket = "secure-s3-source-${data.aws_caller_identity.current.account_id}-${data.aws_region.current.name}"

  tags = merge(local.common_tags, {
    Name = "source-bucket"
  })
}

resource "aws_s3_bucket_public_access_block" "source" {
  bucket = aws_s3_bucket.source.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "source" {
  bucket = aws_s3_bucket.source.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "source" {
  bucket = aws_s3_bucket.source.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_logging" "source" {
  bucket        = aws_s3_bucket.source.id
  target_bucket = aws_s3_bucket.log_destination.id
  target_prefix = "log/"

  depends_on = [
    aws_s3_bucket_policy.log_destination
  ]
}
