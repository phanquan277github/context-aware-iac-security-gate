terraform {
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

variable "bucket_suffix" {
  description = "A suffix to append to bucket names to ensure uniqueness."
  type        = string
  default     = "test"
}

locals {
  # Suffix for all resources to ensure uniqueness and prevent collisions.
  name_suffix = "${var.bucket_suffix}-${random_string.suffix.result}"
  common_tags = {
    ManagedBy   = "Terraform"
    Environment = "SecurityHardened"
  }
}

resource "random_string" "suffix" {
  length  = 8
  special = false
  upper   = false
}

resource "aws_kms_key" "s3_key" {
  description             = "KMS key for S3 bucket server-side encryption"
  enable_key_rotation     = true
  deletion_window_in_days = 10
  tags                    = local.common_tags

  policy = jsonencode({
    Version = "2012-10-17",
    Id      = "kms-s3-key-policy",
    Statement = [
      {
        Sid    = "Enable IAM User Permissions",
        Effect = "Allow",
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        },
        Action   = "kms:*",
        Resource = "*"
      }
    ]
  })
}

resource "aws_s3_bucket" "logging_bucket" {
  bucket = "s3-access-logs-${local.name_suffix}"
  tags   = local.common_tags
}

resource "aws_s3_bucket_acl" "logging_bucket_acl" {
  bucket = aws_s3_bucket.logging_bucket.id
  acl    = "log-delivery-write"
}

resource "aws_s3_bucket_ownership_controls" "logging_bucket_ownership" {
  bucket = aws_s3_bucket.logging_bucket.id
  rule {
    object_ownership = "BucketOwnerPreferred"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "logging_bucket_sse" {
  bucket = aws_s3_bucket.logging_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "logging_bucket_pab" {
  bucket = aws_s3_bucket.logging_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "logging_bucket_versioning" {
  bucket = aws_s3_bucket.logging_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket" "cloudgoat_data_bucket" {
  bucket = "cloudgoat-data-bucket-${local.name_suffix}"
  tags   = local.common_tags
}

resource "aws_s3_bucket_acl" "cloudgoat_data_bucket_acl" {
  bucket = aws_s3_bucket.cloudgoat_data_bucket.id
  acl    = "private"
}

resource "aws_s3_bucket_ownership_controls" "cloudgoat_data_bucket_ownership" {
  bucket = aws_s3_bucket.cloudgoat_data_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "cloudgoat_data_bucket_sse" {
  bucket = aws_s3_bucket.cloudgoat_data_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "cloudgoat_data_bucket_pab" {
  bucket = aws_s3_bucket.cloudgoat_data_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "cloudgoat_data_bucket_versioning" {
  bucket = aws_s3_bucket.cloudgoat_data_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_logging" "cloudgoat_data_bucket_logging" {
  bucket = aws_s3_bucket.cloudgoat_data_bucket.id

  target_bucket = aws_s3_bucket.logging_bucket.id
  target_prefix = "log/cloudgoat/"
}

resource "aws_s3_bucket_policy" "cloudgoat_data_bucket_policy" {
  bucket = aws_s3_bucket.cloudgoat_data_bucket.id
  policy = data.aws_iam_policy_document.s3_tls_policy_cloudgoat.json
}

data "aws_iam_policy_document" "s3_tls_policy_cloudgoat" {
  statement {
    sid    = "AllowSSLRequestsOnly"
    effect = "Deny"
    principals {
      type        = "*"
      identifiers = ["*"]
    }
    actions = [
      "s3:*"
    ]
    resources = [
      aws_s3_bucket.cloudgoat_data_bucket.arn,
      "${aws_s3_bucket.cloudgoat_data_bucket.arn}/*"
    ]
    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

resource "aws_s3_bucket" "web_data_bucket" {
  bucket = "web-data-bucket-${local.name_suffix}"
  tags   = local.common_tags
}

resource "aws_s3_bucket_acl" "web_data_bucket_acl" {
  bucket = aws_s3_bucket.web_data_bucket.id
  acl    = "private"
}

resource "aws_s3_bucket_ownership_controls" "web_data_bucket_ownership" {
  bucket = aws_s3_bucket.web_data_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "web_data_bucket_sse" {
  bucket = aws_s3_bucket.web_data_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "web_data_bucket_pab" {
  bucket = aws_s3_bucket.web_data_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "web_data_bucket_versioning" {
  bucket = aws_s3_bucket.web_data_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_logging" "web_data_bucket_logging" {
  bucket = aws_s3_bucket.web_data_bucket.id

  target_bucket = aws_s3_bucket.logging_bucket.id
  target_prefix = "log/webdata/"
}

resource "aws_s3_object" "order_data" {
  bucket       = aws_s3_bucket.web_data_bucket.id
  key          = "order_data2.csv"
  source       = "${path.module}/order_data2.csv"
  etag         = filemd5("${path.module}/order_data2.csv")
  content_type = "text/csv"

  server_side_encryption = "aws:kms"
  kms_key_id             = aws_kms_key.s3_key.arn
}

resource "local_file" "csv_data" {
  content  = "order_id,customer_id,product_id,quantity,order_date\n1001,C001,P001,2,2023-01-15\n1002,C002,P002,1,2023-01-16"
  filename = "${path.module}/order_data2.csv"
}

data "aws_caller_identity" "current" {}

resource "aws_s3_bucket_policy" "web_data_bucket_policy" {
  bucket = aws_s3_bucket.web_data_bucket.id
  policy = data.aws_iam_policy_document.s3_tls_policy_web_data.json
}

data "aws_iam_policy_document" "s3_tls_policy_web_data" {
  statement {
    sid    = "AllowSSLRequestsOnly"
    effect = "Deny"
    principals {
      type        = "*"
      identifiers = ["*"]
    }
    actions = [
      "s3:*"
    ]
    resources = [
      aws_s3_bucket.web_data_bucket.arn,
      "${aws_s3_bucket.web_data_bucket.arn}/*"
    ]
    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
  statement {
    sid       = "DenyPublicPutObject"
    effect    = "Deny"
    actions   = ["s3:PutObject"]
    resources = ["${aws_s3_bucket.web_data_bucket.arn}/*"]
    principals {
      type        = "*"
      identifiers = ["*"]
    }
    condition {
      test     = "StringNotEquals"
      variable = "aws:PrincipalAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }
}
