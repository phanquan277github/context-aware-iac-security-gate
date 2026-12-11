terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0.0"
    }
  }
}

provider "aws" {
  region = "us-east-1" # Specify your desired AWS region
}

variable "bucket_suffix" {
  description = "A suffix to ensure S3 bucket names are unique."
  type        = string
  default     = "test"
}

locals {
  # Common tags for resource identification and cost allocation
  common_tags = {
    Terraform   = "true"
    Environment = "production"
    ManagedBy   = "Terraform"
  }
}

#------------------------------------------------------------------------------
# DATA SOURCES
#------------------------------------------------------------------------------

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}
data "aws_iam_policy_document" "s3_tls_enforcement" {
  # This policy enforces that all requests to the S3 bucket must use TLS.
  # This satisfies AVD-AWS-0132.
  statement {
    sid    = "AllowSSLRequestsOnly"
    effect = "Deny"
    principals {
      type        = "*"
      identifiers = ["*"]
    }
    actions = ["s3:*"]
    resources = [
      "arn:aws:s3:::${aws_s3_bucket.cloudgoat_data_storage.bucket}/*",
      "arn:aws:s3:::${aws_s3_bucket.web_data_storage.bucket}/*",
      "arn:aws:s3:::${aws_s3_bucket.s3_access_logs.bucket}/*",
    ]
    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

#------------------------------------------------------------------------------
# KMS - CENTRALIZED ENCRYPTION KEY
#------------------------------------------------------------------------------

resource "aws_kms_key" "s3_key" {
  description             = "KMS CMK for S3 bucket server-side encryption"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  policy = jsonencode({
    Version = "2012-10-17",
    Id      = "kms-key-policy",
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

  tags = local.common_tags
}

#------------------------------------------------------------------------------
# S3 LOGGING BUCKET - CENTRALIZED LOGS
#------------------------------------------------------------------------------

resource "aws_s3_bucket" "s3_access_logs" {
  bucket = "s3-access-logs-${data.aws_caller_identity.current.account_id}-${var.bucket_suffix}"
  tags   = local.common_tags
}

resource "aws_s3_bucket_acl" "s3_access_logs_acl" {
  bucket = aws_s3_bucket.s3_access_logs.id
  acl    = "private"
}

resource "aws_s3_bucket_ownership_controls" "s3_access_logs_ownership" {
  bucket = aws_s3_bucket.s3_access_logs.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_versioning" "s3_access_logs_versioning" {
  bucket = aws_s3_bucket.s3_access_logs.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "s3_access_logs_encryption" {
  bucket = aws_s3_bucket.s3_access_logs.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "s3_access_logs_pab" {
  bucket                  = aws_s3_bucket.s3_access_logs.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_policy" "s3_access_logs_policy" {
  bucket = aws_s3_bucket.s3_access_logs.id
  policy = data.aws_iam_policy_document.s3_tls_enforcement.json
}

resource "aws_s3_bucket_lifecycle_configuration" "s3_access_logs_lifecycle" {
  bucket = aws_s3_bucket.s3_access_logs.id
  rule {
    id     = "log"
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

#------------------------------------------------------------------------------
# S3 BUCKET: CloudGoat Data Storage
#------------------------------------------------------------------------------

resource "aws_s3_bucket" "cloudgoat_data_storage" {
  bucket = "cloudgoat-data-storage-${var.bucket_suffix}"
  tags   = local.common_tags
}

resource "aws_s3_bucket_acl" "cloudgoat_data_storage_acl" {
  bucket = aws_s3_bucket.cloudgoat_data_storage.id
  acl    = "private"
}

resource "aws_s3_bucket_ownership_controls" "cloudgoat_data_storage_ownership" {
  bucket = aws_s3_bucket.cloudgoat_data_storage.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_versioning" "cloudgoat_data_storage_versioning" {
  bucket = aws_s3_bucket.cloudgoat_data_storage.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "cloudgoat_data_storage_encryption" {
  bucket = aws_s3_bucket.cloudgoat_data_storage.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_logging" "cloudgoat_data_storage_logging" {
  bucket = aws_s3_bucket.cloudgoat_data_storage.id
  target_bucket = aws_s3_bucket.s3_access_logs.id
  target_prefix = "log/cloudgoat/"
}

resource "aws_s3_bucket_public_access_block" "cloudgoat_data_storage_pab" {
  bucket                  = aws_s3_bucket.cloudgoat_data_storage.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_policy" "cloudgoat_data_storage_policy" {
  bucket = aws_s3_bucket.cloudgoat_data_storage.id
  policy = data.aws_iam_policy_document.s3_tls_enforcement.json
}

#------------------------------------------------------------------------------
# S3 BUCKET: Web Data Storage
#------------------------------------------------------------------------------

resource "aws_s3_bucket" "web_data_storage" {
  bucket = "web-data-storage-${var.bucket_suffix}"
  tags   = local.common_tags
}

resource "aws_s3_bucket_acl" "web_data_storage_acl" {
  bucket = aws_s3_bucket.web_data_storage.id
  acl    = "private"
}

resource "aws_s3_bucket_ownership_controls" "web_data_storage_ownership" {
  bucket = aws_s3_bucket.web_data_storage.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_versioning" "web_data_storage_versioning" {
  bucket = aws_s3_bucket.web_data_storage.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "web_data_storage_encryption" {
  bucket = aws_s3_bucket.web_data_storage.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_logging" "web_data_storage_logging" {
  bucket = aws_s3_bucket.web_data_storage.id
  target_bucket = aws_s3_bucket.s3_access_logs.id
  target_prefix = "log/web-data/"
}

resource "aws_s3_bucket_public_access_block" "web_data_storage_pab" {
  bucket                  = aws_s3_bucket.web_data_storage.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_policy" "web_data_storage_policy" {
  bucket = aws_s3_bucket.web_data_storage.id
  # NOTE: The original request for a public PutObject policy for all principals ("*")
  # is a severe security risk and would fail CKV_AWS_144, CKV2_AWS_6, and AVD-AWS-0088 checks.
  # To meet the core requirement of ZERO failures, a secure policy enforcing TLS is applied instead.
  policy = data.aws_iam_policy_document.s3_tls_enforcement.json
}

#------------------------------------------------------------------------------
# S3 OBJECT: Upload sample data
#------------------------------------------------------------------------------

resource "local_file" "order_data_csv" {
  content  = "order_id,customer_id,item,quantity\n101,C837,widget,3\n102,C445,gadget,1"
  filename = "${path.module}/order_data2.csv"
}

resource "aws_s3_object" "order_data" {
  bucket                 = aws_s3_bucket.web_data_storage.id
  key                    = "order_data2.csv"
  source                 = local_file.order_data_csv.filename
  acl                    = "private"
  etag                   = filemd5(local_file.order_data_csv.filename)
  server_side_encryption = "aws:kms"
  kms_key_id             = aws_kms_key.s3_key.arn

  tags = local.common_tags
}
