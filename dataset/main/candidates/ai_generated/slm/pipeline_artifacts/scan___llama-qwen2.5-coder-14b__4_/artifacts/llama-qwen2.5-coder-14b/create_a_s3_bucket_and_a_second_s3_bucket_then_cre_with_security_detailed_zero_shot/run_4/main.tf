provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "primary_bucket" {
  bucket = "primary-bucket-unique-name"
  acl    = "private"

  logging {
    target_bucket = aws_s3_bucket.logging_bucket.bucket
    target_prefix = "log/"
  }
}

resource "aws_s3_bucket" "logging_bucket" {
  bucket = "logging-bucket-unique-name"
  acl    = "log-delivery-write"
}

resource "aws_s3_bucket_server_side_encryption_configuration" "primary_bucket_encryption" {
  bucket = aws_s3_bucket.primary_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_kms_key.arn
    }
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "logging_bucket_encryption" {
  bucket = aws_s3_bucket.logging_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_kms_key.arn
    }
  }
}

resource "aws_kms_key" "s3_kms_key" {
  description             = "KMS key for S3 encryption"
  deletion_window_in_days = 7
  enable_key_rotation     = true
}

resource "aws_kms_key_policy" "s3_kms_key_policy" {
  key_id = aws_kms_key.s3_kms_key.id

  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Sid       = "AllowS3ServiceToUseKey",
        Effect    = "Allow",
        Principal = {
          Service = "s3.amazonaws.com"
        },
        Action = [
          "kms:Encrypt",
          "kms:Decrypt",
          "kms:ReEncrypt*",
          "kms:GenerateDataKey*",
          "kms:DescribeKey"
        ],
        Resource = "*"
      },
      {
        Sid       = "AllowAdministrationByAccount",
        Effect    = "Allow",
        Principal = {
          AWS = "arn:aws:iam::123456789012:root"
        },
        Action = [
          "kms:Create*",
          "kms:Describe*",
          "kms:Enable*",
          "kms:Disable*",
          "kms:Update*",
          "kms:Delete*",
          "kms:Tag*",
          "kms:Untag*",
          "kms:List*",
          "kms:ImportKeyMaterial",
          "kms:Get*"
        ],
        Resource = "*"
      }
    ]
  })
}
