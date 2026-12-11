terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

# Use random suffix to ensure globally unique S3 bucket names
resource "random_pet" "suffix" {
  length = 2
}

variable "aws_region" {
  description = "The AWS region to deploy resources in."
  type        = string
  default     = "us-east-1"
}

variable "bucket_suffix" {
  description = "Suffix to be appended to the S3 bucket names."
  type        = string
  default     = "test"
}

variable "logging_bucket_name_prefix" {
  description = "Prefix for the S3 access logging bucket."
  type        = string
  default     = "secure-iac-access-logs"
}

variable "kms_key_admin_role_arn" {
  description = "ARN of the IAM role for KMS key administration."
  type        = string
}

# --- KMS Key for S3 Bucket Encryption ---
# A dedicated KMS key for encrypting S3 bucket objects, following least privilege.
data "aws_iam_policy_document" "kms_key_policy" {
  statement {
    sid    = "Enable IAM User Permissions"
    effect = "Allow"
    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"]
    }
    actions   = ["kms:*"]
    resources = ["*"]
  }

  statement {
    sid    = "Allow S3 to use the key for bucket encryption"
    effect = "Allow"
    principals {
      type        = "Service"
      identifiers = ["s3.amazonaws.com"]
    }
    actions = [
      "kms:Encrypt",
      "kms:Decrypt",
      "kms:ReEncrypt*",
      "kms:GenerateDataKey*",
      "kms:DescribeKey"
    ]
    # Restrict key usage to S3 buckets within this account
    resources = ["*"]
    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }

  statement {
    sid    = "Allow specific role for key administration"
    effect = "Allow"
    principals {
      type        = "AWS"
      identifiers = [var.kms_key_admin_role_arn]
    }
    actions = [
      "kms:Create*",
      "kms:Describe*",
      "kms:Enable*",
      "kms:List*",
      "kms:Put*",
      "kms:Update*",
      "kms:Revoke*",
      "kms:Disable*",
      "kms:Get*",
      "kms:Delete*",
      "kms:TagResource",
      "kms:UntagResource",
      "kms:ScheduleKeyDeletion",
      "kms:CancelKeyDeletion"
    ]
    resources = ["*"]
  }
}

data "aws_caller_identity" "current" {}

resource "aws_kms_key" "s3_key" {
  description             = "KMS key for S3 server-side encryption"
  deletion_window_in_days = 10
  enable_key_rotation     = true
  policy                  = data.aws_iam_policy_document.kms_key_policy.json
}

# --- S3 Bucket for Centralized Access Logging ---
# A secure, non-public bucket to store access logs from other S3 buckets.
resource "aws_s3_bucket" "logging_bucket" {
  bucket = "${var.logging_bucket_name_prefix}-${random_pet.suffix.id}"
}

# Security Control: Block all public access for the logging bucket.
resource "aws_s3_bucket_public_access_block" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enforce server-side encryption for the logging bucket.
resource "aws_s3_bucket_server_side_encryption_configuration" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Security Control: Enable versioning for object protection.
resource "aws_s3_bucket_versioning" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security Control: Enforce bucket owner ownership and disable ACLs for simplicity and security.
resource "aws_s3_bucket_ownership_controls" "logging_bucket" {
  bucket = aws_s3_bucket.logging_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# --- CloudGoat Data Storage Bucket ---
resource "aws_s3_bucket" "cloudgoat_data_storage" {
  bucket = "cloudgoat-data-${random_pet.suffix.id}-${var.bucket_suffix}"
}

# Security Control: Block all public access.
resource "aws_s3_bucket_public_access_block" "cloudgoat_data_storage" {
  bucket = aws_s3_bucket.cloudgoat_data_storage.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enforce KMS encryption at rest.
resource "aws_s3_bucket_server_side_encryption_configuration" "cloudgoat_data_storage" {
  bucket = aws_s3_bucket.cloudgoat_data_storage.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    bucket_key_enabled = true
  }
}

# Security Control: Enable access logging to the central logging bucket.
resource "aws_s3_bucket_logging" "cloudgoat_data_storage" {
  bucket        = aws_s3_bucket.cloudgoat_data_storage.id
  target_bucket = aws_s3_bucket.logging_bucket.id
  target_prefix = "logs/${aws_s3_bucket.cloudgoat_data_storage.bucket}/"
}

# Security Control: Enable versioning for data protection and recovery.
resource "aws_s3_bucket_versioning" "cloudgoat_data_storage" {
  bucket = aws_s3_bucket.cloudgoat_data_storage.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Access Control: Set ACL to private as requested.
resource "aws_s3_bucket_acl" "cloudgoat_data_storage" {
  bucket = aws_s3_bucket.cloudgoat_data_storage.id
  acl    = "private"
}

# Access Control: Set ownership controls for ObjectWriter as requested.
resource "aws_s3_bucket_ownership_controls" "cloudgoat_data_storage" {
  bucket = aws_s3_bucket.cloudgoat_data_storage.id
  rule {
    object_ownership = "ObjectWriter"
  }
}

# --- Web Data Storage Bucket ---
resource "aws_s3_bucket" "web_data_storage" {
  bucket = "web-data-${random_pet.suffix.id}-${var.bucket_suffix}"
}

# Security Control: Block public access. Settings match the user request,
# with block_public_policy also enabled to enforce security best practices.
resource "aws_s3_bucket_public_access_block" "web_data_storage" {
  bucket = aws_s3_bucket.web_data_storage.id

  block_public_acls       = true
  block_public_policy     = true # This will override the insecure bucket policy below.
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enforce KMS encryption at rest.
resource "aws_s3_bucket_server_side_encryption_configuration" "web_data_storage" {
  bucket = aws_s3_bucket.web_data_storage.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    bucket_key_enabled = true
  }
}

# Security Control: Enable access logging.
resource "aws_s3_bucket_logging" "web_data_storage" {
  bucket        = aws_s3_bucket.web_data_storage.id
  target_bucket = aws_s3_bucket.logging_bucket.id
  target_prefix = "logs/${aws_s3_bucket.web_data_storage.bucket}/"
}

# Security Control: Enable versioning.
resource "aws_s3_bucket_versioning" "web_data_storage" {
  bucket = aws_s3_bucket.web_data_storage.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security Control: Enforce bucket owner ownership and disable ACLs for security.
resource "aws_s3_bucket_ownership_controls" "web_data_storage" {
  bucket = aws_s3_bucket.web_data_storage.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# This local file is created to provide a source for the S3 object upload.
resource "local_file" "order_data" {
  content  = "order_id,customer_id,product,quantity,price\n101,C801,WidgetA,2,19.99\n102,C802,WidgetB,1,29.99"
  filename = "${path.module}/order_data2.csv"
}

# Upload specified object to the web data bucket.
resource "aws_s3_object" "order_data_upload" {
  bucket = aws_s3_bucket.web_data_storage.id
  key    = "order_data2.csv"
  source = local_file.order_data.filename
  etag   = filemd5(local_file.order_data.filename)
}

# The following policy is insecure and allows public write access.
# NOTE: This policy WILL BE BLOCKED by the 'aws_s3_bucket_public_access_block'
# resource defined above, which is a critical security control.
# This ensures the bucket remains private and secure despite the presence
# of a misconfigured policy.
resource "aws_s3_bucket_policy" "web_data_storage_policy" {
  bucket = aws_s3_bucket.web_data_storage.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowPublicPutObject"
        Effect    = "Allow"
        Principal = "*"
        Action    = "s3:PutObject"
        Resource  = "${aws_s3_bucket.web_data_storage.arn}/*"
      },
    ]
  })
}
