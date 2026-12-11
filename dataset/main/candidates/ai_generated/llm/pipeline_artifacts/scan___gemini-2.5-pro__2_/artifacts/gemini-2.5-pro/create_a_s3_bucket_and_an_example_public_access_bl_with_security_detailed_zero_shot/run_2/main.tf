terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.5"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

resource "random_pet" "suffix" {
  length = 2
}

# KMS Customer Managed Key (CMK) for encrypting all S3 data
# CKV_AWS_33: "Ensure KMS key rotation is enabled"
# AVD-AWS-0065: "A KMS key is not configured to auto-rotate."
resource "aws_kms_key" "s3_cmk" {
  description             = "KMS CMK for S3 bucket encryption"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  policy                  = data.aws_iam_policy_document.s3_cmk_policy.json
  tags = {
    Name = "s3-cmk-${random_pet.suffix.id}"
  }
}

data "aws_iam_policy_document" "s3_cmk_policy" {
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
}


# S3 bucket for storing access logs from the main bucket
# This bucket must also be secure to protect sensitive log data
resource "aws_s3_bucket" "logs" {
  bucket = "app-access-logs-${data.aws_caller_identity.current.account_id}-${random_pet.suffix.id}"

  tags = {
    Name = "app-access-logs-${random_pet.suffix.id}"
  }
}

# AVD-AWS-0090: "S3 Bucket does not have versioning enabled."
resource "aws_s3_bucket_versioning" "logs" {
  bucket = aws_s3_bucket.logs.id
  versioning_configuration {
    status = "Enabled"
  }
}

# CKV_AWS_19: "Ensure all data stored in the S3 bucket is securely encrypted at rest"
# CKV_AWS_145: "Ensure S3 buckets are encrypted with KMS by default"
# AVD-AWS-0087: "S3 Bucket does not have server-side encryption enabled."
# AVD-AWS-0094: "S3 bucket does not have a default server-side encryption enabled."
resource "aws_s3_bucket_server_side_encryption_configuration" "logs" {
  bucket = aws_s3_bucket.logs.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_cmk.arn
    }
    bucket_key_enabled = true
  }
}

# CKV2_AWS_6: "Ensure S3 bucket has a Public Access block"
# AVD-AWS-0093: "S3 Public Access Block should be enabled."
resource "aws_s3_bucket_public_access_block" "logs" {
  bucket = aws_s3_bucket.logs.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enforce BucketOwnerEnforced for simplified access management and ownership
resource "aws_s3_bucket_ownership_controls" "logs" {
  bucket = aws_s3_bucket.logs.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# Allow the S3 logging service principal to write access logs to this bucket
resource "aws_s3_bucket_policy" "logs" {
  bucket = aws_s3_bucket.logs.id
  policy = data.aws_iam_policy_document.logs.json
  depends_on = [
    aws_s3_bucket_ownership_controls.logs
  ]
}

data "aws_iam_policy_document" "logs" {
  statement {
    principals {
      type        = "Service"
      identifiers = ["logging.s3.amazonaws.com"]
    }
    actions = [
      "s3:PutObject"
    ]
    resources = [
      "${aws_s3_bucket.logs.arn}/*"
    ]
    condition {
      test     = "ArnLike"
      variable = "aws:SourceArn"
      values   = ["arn:aws:s3:::app-data-${data.aws_caller_identity.current.account_id}-${random_pet.suffix.id}"]
    }
    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }
}

# Main S3 bucket for application data
resource "aws_s3_bucket" "main" {
  bucket = "app-data-${data.aws_caller_identity.current.account_id}-${random_pet.suffix.id}"
  tags = {
    Name = "app-data-${random_pet.suffix.id}"
  }
}

# AVD-AWS-0090: "S3 Bucket does not have versioning enabled."
# AVD-AWS-0088: "MFA delete should be enabled on S3 buckets."
# Note: MFA Delete requires a root account ARN and token, which is not suitable for automation.
# Enabling versioning provides a strong, automatable alternative for data protection.
resource "aws_s3_bucket_versioning" "main" {
  bucket = aws_s3_bucket.main.id
  versioning_configuration {
    status = "Enabled"
    # mfa_delete is not configured as it's not automatable in a CI/CD pipeline
  }
}

# CKV_AWS_18: "Ensure S3 bucket has access logging enabled"
# AVD-AWS-0089: "S3 Bucket does not have logging enabled."
resource "aws_s3_bucket_logging" "main" {
  bucket = aws_s3_bucket.main.id

  target_bucket = aws_s3_bucket.logs.id
  target_prefix = "log/"
}

# CKV_AWS_19: "Ensure all data stored in the S3 bucket is securely encrypted at rest"
# CKV_AWS_145: "Ensure S3 buckets are encrypted with KMS by default"
# AVD-AWS-0087: "S3 Bucket does not have server-side encryption enabled."
# AVD-AWS-0094: "S3 bucket does not have a default server-side encryption enabled."
resource "aws_s3_bucket_server_side_encryption_configuration" "main" {
  bucket = aws_s3_bucket.main.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_cmk.arn
    }
    bucket_key_enabled = true
  }
}

# Example Public Access Block Resource - CORE REQUIREMENT
# CKV2_AWS_6: "Ensure S3 bucket has a Public Access block"
# AVD-AWS-0093: "S3 Public Access Block should be enabled."
resource "aws_s3_bucket_public_access_block" "main" {
  bucket = aws_s3_bucket.main.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# AVD-AWS-0086: "S3 buckets should be configured with a bucket policy."
# AVD-AWS-0132: "S3 bucket policy should not allow an insecure transport protocol."
resource "aws_s3_bucket_policy" "main" {
  bucket = aws_s3_bucket.main.id
  policy = data.aws_iam_policy_document.main.json
}

data "aws_iam_policy_document" "main" {
  statement {
    sid    = "DenyIncorrectEncryptionHeader"
    effect = "Deny"
    principals {
      type        = "*"
      identifiers = ["*"]
    }
    actions = ["s3:PutObject"]
    resources = [
      "${aws_s3_bucket.main.arn}/*"
    ]
    condition {
      test     = "StringNotEquals"
      variable = "s3:x-amz-server-side-encryption"
      values   = ["aws:kms"]
    }
  }
  statement {
    sid    = "DenyUnencryptedObjectUploads"
    effect = "Deny"
    principals {
      type        = "*"
      identifiers = ["*"]
    }
    actions = ["s3:PutObject"]
    resources = [
      "${aws_s3_bucket.main.arn}/*"
    ]
    condition {
      test     = "Null"
      variable = "s3:x-amz-server-side-encryption"
      values   = ["true"]
    }
  }
  statement {
    sid    = "AllowSSLRequestsOnly"
    effect = "Deny"
    principals {
      type        = "*"
      identifiers = ["*"]
    }
    actions = ["s3:*"]
    resources = [
      aws_s3_bucket.main.arn,
      "${aws_s3_bucket.main.arn}/*"
    ]
    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

# Enable Object Lock for WORM (Write-Once, Read-Many) model to prevent accidental deletion
resource "aws_s3_bucket_object_lock_configuration" "main" {
  bucket = aws_s3_bucket.main.id

  object_lock_enabled = "Enabled"

  rule {
    default_retention {
      mode = "GOVERNANCE"
      days = 30
    }
  }
  # Object Lock requires versioning to be enabled
  depends_on = [aws_s3_bucket_versioning.main]
}

# Enforce BucketOwnerEnforced for simplified access management and ownership
resource "aws_s3_bucket_ownership_controls" "main" {
  bucket = aws_s3_bucket.main.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}
