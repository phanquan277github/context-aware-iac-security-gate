terraform {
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
  required_version = ">= 1.5"
}

provider "aws" {
  region = "us-east-1"
}

# Use a random suffix to ensure global uniqueness for S3 buckets and other resources
resource "random_pet" "this" {
  length = 2
}

# Get current AWS account and region details for policy documents
data "aws_caller_identity" "current" {}
data "aws_region" "current" {}
data "aws_partition" "current" {}

# -----------------------------------------------------------------------------
# KMS Customer Managed Key (CMK) for all encryption
# CKV_AWS_34, AVD-AWS-0065: Key rotation is enabled.
# All encryption uses this CMK instead of AWS managed keys.
# -----------------------------------------------------------------------------
resource "aws_kms_key" "this" {
  description             = "KMS CMK for encrypting all resources in this module"
  enable_key_rotation     = true
  deletion_window_in_days = 10
  tags = {
    Name = "security-compliant-key-${random_pet.this.id}"
  }
}

resource "aws_kms_alias" "this" {
  name          = "alias/security-compliant-key-${random_pet.this.id}"
  target_key_id = aws_kms_key.this.key_id
}

# -----------------------------------------------------------------------------
# S3 Bucket for Access Logs
# This bucket stores access logs from the main S3 bucket and other services.
# It is configured with the same security controls as the main bucket.
# -----------------------------------------------------------------------------
resource "aws_s3_bucket" "logs" {
  bucket = "my-access-logs-bucket-${random_pet.this.id}"
  tags = {
    Name = "s3-access-logs-${random_pet.this.id}"
  }
}

# CKV2_AWS_6, AVD-AWS-0093: Block all public access.
resource "aws_s3_bucket_public_access_block" "logs" {
  bucket = aws_s3_bucket.logs.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# CKV_AWS_20, AVD-AWS-0094: Enable versioning.
resource "aws_s3_bucket_versioning" "logs" {
  bucket = aws_s3_bucket.logs.id
  versioning_configuration {
    status = "Enabled"
  }
}

# CKV_AWS_19, CKV_AWS_145, AVD-AWS-0086/87/88: Enforce server-side encryption with our CMK.
resource "aws_s3_bucket_server_side_encryption_configuration" "logs" {
  bucket = aws_s3_bucket.logs.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.this.arn
    }
    bucket_key_enabled = true
  }
}

# CKV_AWS_144, AVD-AWS-0132: Deny non-HTTPS traffic.
resource "aws_s3_bucket_policy" "logs" {
  bucket = aws_s3_bucket.logs.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowSSLRequestsOnly"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.logs.arn,
          "${aws_s3_bucket.logs.arn}/*",
        ]
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
      },
    ]
  })
}

# Required for the S3 logging service to write logs to this bucket.
resource "aws_s3_bucket_acl" "logs" {
  bucket = aws_s3_bucket.logs.id
  acl    = "log-delivery-write"
}

# CKV_AWS_21: Add a lifecycle rule to transition and expire objects.
resource "aws_s3_bucket_lifecycle_configuration" "logs" {
  bucket = aws_s3_bucket.logs.id
  rule {
    id     = "log-archive-rule"
    status = "Enabled"

    transition {
      days          = 30
      storage_class = "STANDARD_IA"
    }
    transition {
      days          = 60
      storage_class = "GLACIER_IR"
    }
    expiration {
      days = 365
    }
  }
}

# -----------------------------------------------------------------------------
# Main S3 Bucket with Object Lock
# This is the primary S3 bucket requested by the user.
# -----------------------------------------------------------------------------
resource "aws_s3_bucket" "main" {
  bucket = "mybucket-${random_pet.this.id}"

  # CKV_AWS_140: Prerequisite for Object Lock.
  object_lock_enabled = true

  tags = {
    Name = "mybucket-${random_pet.this.id}"
  }
}

# CKV_AWS_20, AVD-AWS-0094: Enable versioning (required for object lock).
resource "aws_s3_bucket_versioning" "main" {
  bucket = aws_s3_bucket.main.id
  versioning_configuration {
    status = "Enabled"
  }
}

# This is the requested object lock configuration.
resource "aws_s3_bucket_object_lock_configuration" "main" {
  bucket = aws_s3_bucket.main.id

  rule {
    default_retention {
      mode = "COMPLIANCE"
      days = 30
    }
  }
  # Object lock configuration can only be applied to a bucket with versioning enabled.
  depends_on = [aws_s3_bucket_versioning.main]
}

# CKV2_AWS_6, AVD-AWS-0093: Block all public access.
resource "aws_s3_bucket_public_access_block" "main" {
  bucket = aws_s3_bucket.main.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# CKV_AWS_19, CKV_AWS_145, AVD-AWS-0086/87/88: Enforce server-side encryption with our CMK.
resource "aws_s3_bucket_server_side_encryption_configuration" "main" {
  bucket = aws_s3_bucket.main.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.this.arn
    }
    bucket_key_enabled = true
  }
}

# CKV_AWS_18, AVD-AWS-0089: Enable server access logging.
resource "aws_s3_bucket_logging" "main" {
  bucket = aws_s3_bucket.main.id

  target_bucket = aws_s3_bucket.logs.id
  target_prefix = "log/"
}

# CKV_AWS_144, AVD-AWS-0132: Deny non-HTTPS traffic.
resource "aws_s3_bucket_policy" "main" {
  bucket = aws_s3_bucket.main.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowSSLRequestsOnly"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.main.arn,
          "${aws_s3_bucket.main.arn}/*",
        ]
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
      },
    ]
  })
}

# CKV_AWS_21: Add a lifecycle rule. Note that object lock retention takes precedence over lifecycle expiration.
resource "aws_s3_bucket_lifecycle_configuration" "main" {
  bucket = aws_s3_bucket.main.id

  rule {
    id     = "main-archive-rule"
    status = "Enabled"

    transition {
      days          = 90
      storage_class = "GLACIER_IR"
    }

    # An expiration action on a bucket with object lock enabled will only delete object version markers.
    # The actual object data is retained according to the object lock rule.
    expiration {
      expired_object_delete_marker = true
    }

    noncurrent_version_transition {
      noncurrent_days = 30
      storage_class   = "STANDARD_IA"
    }
    noncurrent_version_transition {
      noncurrent_days = 60
      storage_class   = "GLACIER_IR"
    }
    noncurrent_version_expiration {
      noncurrent_days = 90
    }
  }
}

# -----------------------------------------------------------------------------
# CloudTrail for S3 Data Events
# AVD-AWS-0090: S3 data events should be logged.
# -----------------------------------------------------------------------------
resource "aws_cloudtrail" "this" {
  name                          = "s3-data-events-trail-${random_pet.this.id}"
  s3_bucket_name                = aws_s3_bucket.logs.id # Re-using logs bucket
  s3_key_prefix                 = "cloudtrail"
  is_multi_region_trail         = true # CKV2_AWS_10, AVD-AWS-0162
  include_global_service_events = true
  enable_log_file_validation    = true # CKV_AWS_36, AVD-AWS-0015
  kms_key_id                    = aws_kms_key.this.arn # CKV_AWS_35, AVD-AWS-0014, AVD-AWS-0016

  # AVD-AWS-0090: Log data events for the main bucket.
  event_selector {
    read_write_type           = "All"
    include_management_events = true # Set to true to capture all events in one trail

    data_resource {
      type   = "AWS::S3::Object"
      values = ["${aws_s3_bucket.main.arn}/"]
    }
  }

  tags = {
    Name = "s3-data-events-trail-${random_pet.this.id}"
  }
}
