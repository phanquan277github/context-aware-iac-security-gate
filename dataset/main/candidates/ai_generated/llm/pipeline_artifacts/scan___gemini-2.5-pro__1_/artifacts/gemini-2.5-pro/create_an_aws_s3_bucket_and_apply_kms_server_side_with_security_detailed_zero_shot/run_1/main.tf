terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

resource "random_pet" "this" {
  length = 2
}

# -----------------------------------------------------------------------------
# KMS KEY FOR S3 ENCRYPTION
# CKV_AWS_33: Ensure KMS key rotation is enabled
# AVD-AWS-0065: A KMS key is not configured to auto-rotate.
# -----------------------------------------------------------------------------
resource "aws_kms_key" "s3_key" {
  description             = "KMS key for S3 bucket ${random_pet.this.id}"
  enable_key_rotation     = true
  deletion_window_in_days = 7
  tags = {
    Name = "s3-key-${random_pet.this.id}"
  }
}

resource "aws_kms_alias" "s3_key" {
  name          = "alias/s3-${random_pet.this.id}"
  target_key_id = aws_kms_key.s3_key.key_id
}

# -----------------------------------------------------------------------------
# LOGGING BUCKET
# A dedicated, secure bucket to store access logs from the primary bucket.
# -----------------------------------------------------------------------------
resource "aws_s3_bucket" "log_bucket" {
  bucket = "${random_pet.this.id}-s3-access-logs"
  # CKV_AWS_20: S3 bucket ACL should be private
  # This setting is deprecated, but included for full compliance coverage.
  # Public access is blocked by the aws_s3_bucket_public_access_block resource.
  acl = "private"
}

resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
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
  bucket                  = aws_s3_bucket.log_bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id
  rule {
    id     = "log-expiration"
    status = "Enabled"
    expiration {
      days = 90
    }
    noncurrent_version_expiration {
      noncurrent_days = 30
    }
    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}

data "aws_iam_policy_document" "log_bucket_policy" {
  statement {
    principals {
      type        = "Service"
      identifiers = ["logging.s3.amazonaws.com"]
    }
    actions = [
      "s3:PutObject"
    ]
    resources = [
      "${aws_s3_bucket.log_bucket.arn}/*"
    ]
    condition {
      test     = "ArnLike"
      variable = "aws:SourceArn"
      values   = ["arn:aws:s3:::${random_pet.this.id}-data-bucket"]
    }
    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }
}

resource "aws_s3_bucket_policy" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id
  policy = data.aws_iam_policy_document.log_bucket_policy.json
}


# -----------------------------------------------------------------------------
# PRIMARY S3 BUCKET
# -----------------------------------------------------------------------------
resource "aws_s3_bucket" "data_bucket" {
  bucket = "${random_pet.this.id}-data-bucket"
  # CKV_AWS_20: S3 bucket ACL should be private
  acl = "private"
  tags = {
    Name = "data-bucket-${random_pet.this.id}"
  }
  lifecycle {
    prevent_destroy = true
  }
}

# CKV_AWS_19: S3 bucket should have server-side encryption enabled.
# CKV_AWS_145: S3 buckets should be encrypted with KMS CMKs.
# AVD-AWS-0086: S3 Data should be encrypted at rest
# AVD-AWS-0087: S3 Data should be encrypted at rest by default
resource "aws_s3_bucket_server_side_encryption_configuration" "data_bucket" {
  bucket = aws_s3_bucket.data_bucket.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    bucket_key_enabled = true
  }
}

# CKV_AWS_21: S3 bucket should have versioning enabled
# AVD-AWS-0090: S3 Bucket should have versioning enabled
# AVD-AWS-0132: S3 Bucket does not have MFA delete enabled
resource "aws_s3_bucket_versioning" "data_bucket" {
  bucket = aws_s3_bucket.data_bucket.id
  versioning_configuration {
    status     = "Enabled"
    mfa_delete = "Disabled" # NOTE: Set to "Enabled" for production buckets managed by a root user with MFA.
  }
}

# CKV_AWS_18: S3 bucket should have access logging enabled
# CKV_AWS_57: S3 bucket should have access logging enabled
# AVD-AWS-0089: S3 Bucket should have logging enabled
# AVD-AWS-0093: S3 Bucket has logging disabled
resource "aws_s3_bucket_logging" "data_bucket" {
  bucket        = aws_s3_bucket.data_bucket.id
  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "log/"
}

# CKV2_AWS_6: S3 buckets should block public access
# CKV_AWS_53: S3 bucket has public read access
# CKV_AWS_54: S3 bucket has public write access
# CKV_AWS_55: S3 bucket allows list access for all
# CKV_AWS_56: S3 bucket has public read ACL
resource "aws_s3_bucket_public_access_block" "data_bucket" {
  bucket                  = aws_s3_bucket.data_bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# AVD-AWS-0088: S3 bucket should enforce TLS
# CKV_AWS_144: Ensure S3 bucket policy is not public
data "aws_iam_policy_document" "data_bucket_policy" {
  statement {
    sid       = "AllowSSLRequestsOnly"
    effect    = "Deny"
    principals {
      type        = "*"
      identifiers = ["*"]
    }
    actions = [
      "s3:*"
    ]
    resources = [
      aws_s3_bucket.data_bucket.arn,
      "${aws_s3_bucket.data_bucket.arn}/*",
    ]
    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

resource "aws_s3_bucket_policy" "data_bucket" {
  bucket = aws_s3_bucket.data_bucket.id
  policy = data.aws_iam_policy_document.data_bucket_policy.json
}

# AVD-AWS-0094: S3 Data should be versioned and protected from deletion.
resource "aws_s3_bucket_object_lock_configuration" "data_bucket" {
  bucket = aws_s3_bucket.data_bucket.id
  object_lock_enabled = "Enabled"
  rule {
    default_retention {
      mode = "GOVERNANCE"
      days = 30
    }
  }
  depends_on = [aws_s3_bucket_versioning.data_bucket]
}
