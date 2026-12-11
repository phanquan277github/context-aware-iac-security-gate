terraform {
  required_version = ">= 1.5"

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

locals {
  account_id = data.aws_caller_identity.current.account_id
  region     = data.aws_region.current.name
  tags = {
    Terraform   = "true"
    Environment = "production"
    ManagedBy   = "Terraform"
  }
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

resource "random_pet" "unique_suffix" {
  length = 2
}

#------------------------------------------------------------------------------
# KMS Customer Managed Key (CMK) for S3 Encryption
#------------------------------------------------------------------------------

resource "aws_kms_key" "s3_cmk" {
  description             = "KMS CMK for encrypting S3 buckets"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  tags                    = local.tags
}

resource "aws_kms_key_policy" "s3_cmk" {
  key_id = aws_kms_key.s3_cmk.id
  policy = data.aws_iam_policy_document.s3_cmk.json
}

data "aws_iam_policy_document" "s3_cmk" {
  statement {
    sid       = "Enable IAM User Permissions"
    effect    = "Allow"
    actions   = ["kms:*"]
    resources = ["*"]

    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${local.account_id}:root"]
    }
  }
}

#------------------------------------------------------------------------------
# S3 Bucket for Storing Access Logs
# AVD-AWS-0089: Logging buckets do not require logging.
#------------------------------------------------------------------------------

resource "aws_s3_bucket" "log_bucket" {
  bucket = "app-access-logs-${random_pet.unique_suffix.id}-${local.account_id}"
  tags   = local.tags
}

resource "aws_s3_bucket_ownership_controls" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_cmk.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_versioning" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_public_access_block" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_policy" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id
  policy = data.aws_iam_policy_document.log_bucket.json
}

data "aws_iam_policy_document" "log_bucket" {
  statement {
    sid    = "AllowS3LoggingServiceToWrite"
    effect = "Allow"
    principals {
      type        = "Service"
      identifiers = ["logging.s3.amazonaws.com"]
    }
    actions = ["s3:PutObject"]
    resources = [
      "${aws_s3_bucket.log_bucket.arn}/*"
    ]
    condition {
      test     = "ArnLike"
      variable = "aws:SourceArn"
      values   = [aws_s3_bucket.primary_bucket.arn]
    }
    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [local.account_id]
    }
  }

  statement {
    sid    = "EnforceTls"
    effect = "Deny"
    principals {
      type        = "*"
      identifiers = ["*"]
    }
    actions = ["s3:*"]
    resources = [
      aws_s3_bucket.log_bucket.arn,
      "${aws_s3_bucket.log_bucket.arn}/*",
    ]
    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

#------------------------------------------------------------------------------
# Primary S3 Bucket with All Security Features Enabled
#------------------------------------------------------------------------------

resource "aws_s3_bucket" "primary_bucket" {
  bucket = "primary-app-data-${random_pet.unique_suffix.id}-${local.account_id}"
  tags   = local.tags
}

resource "aws_s3_bucket_logging" "primary_bucket" {
  bucket = aws_s3_bucket.primary_bucket.id

  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "log/"
}

resource "aws_s3_bucket_ownership_controls" "primary_bucket" {
  bucket = aws_s3_bucket.primary_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
  depends_on = [aws_s3_bucket_logging.primary_bucket]
}

resource "aws_s3_bucket_server_side_encryption_configuration" "primary_bucket" {
  bucket = aws_s3_bucket.primary_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_cmk.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_versioning" "primary_bucket" {
  bucket = aws_s3_bucket.primary_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_public_access_block" "primary_bucket" {
  bucket = aws_s3_bucket.primary_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_object_lock_configuration" "primary_bucket" {
  bucket = aws_s3_bucket.primary_bucket.id

  object_lock_enabled = "Enabled"

  depends_on = [
    aws_s3_bucket_versioning.primary_bucket,
  ]
}

resource "aws_s3_bucket_policy" "primary_bucket" {
  bucket = aws_s3_bucket.primary_bucket.id
  policy = data.aws_iam_policy_document.primary_bucket.json
}

data "aws_iam_policy_document" "primary_bucket" {
  statement {
    sid    = "EnforceTls"
    effect = "Deny"
    principals {
      type        = "*"
      identifiers = ["*"]
    }
    actions = ["s3:*"]
    resources = [
      aws_s3_bucket.primary_bucket.arn,
      "${aws_s3_bucket.primary_bucket.arn}/*",
    ]
    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}
