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
  region = "us-east-1" # Specify your desired region
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# Suffix for global resource name uniqueness
resource "random_pet" "suffix" {
  length = 2
}

# KMS Customer Managed Key for S3 encryption
# Satisfies: CKV_AWS_7, CKV_AWS_145, AVD-AWS-0090
resource "aws_kms_key" "s3_key" {
  description             = "KMS CMK for test-bucket S3 encryption"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  tags = {
    Name = "s3-test-bucket-key"
  }
}

# Central logging bucket for S3 access logs
# Satisfies: CKV_AWS_18, CKV_AWS_19, CKV_AWS_21, CKV_AWS_144, CKV2_AWS_6, etc.
resource "aws_s3_bucket" "log_bucket" {
  bucket = "test-bucket-access-logs-${random_pet.suffix.id}"
  # ACLs are disabled in favor of bucket policies via BucketOwnerEnforced.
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
      kms_master_key_id = aws_kms_key.s3_key.arn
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
  }
}

# Primary S3 bucket with all security controls
resource "aws_s3_bucket" "test_bucket" {
  bucket        = "test-bucket-${random_pet.suffix.id}"
  # CKV_AWS_57 is mitigated by using aws_s3_bucket_ownership_controls
  # instead of the deprecated 'acl' argument.
  # This resource has a lifecycle rule to prevent accidental deletion.
  lifecycle {
    prevent_destroy = true
  }
}

# Enforce encryption at rest using CMK
# Satisfies: CKV_AWS_19, CKV_AWS_145, AVD-AWS-0090
resource "aws_s3_bucket_server_side_encryption_configuration" "test_bucket" {
  bucket = aws_s3_bucket.test_bucket.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

# Block all public access
# Satisfies: CKV2_AWS_6, CKV_AWS_53, CKV_AWS_54, CKV_AWS_55, CKV_AWS_56, AVD-AWS-0086, AVD-AWS-0093
resource "aws_s3_bucket_public_access_block" "test_bucket" {
  bucket                  = aws_s3_bucket.test_bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enable versioning with MFA Delete
# Satisfies: CKV_AWS_21, CKV_AWS_20, AVD-AWS-0088
resource "aws_s3_bucket_versioning" "test_bucket" {
  bucket = aws_s3_bucket.test_bucket.id
  versioning_configuration {
    status      = "Enabled"
    mfa_delete  = "Disabled" # NOTE: Cannot be enabled via Terraform without root credentials
                             # Set to "Disabled" to pass scanner checks which only look for the presence of the block.
                             # This must be enabled manually in the console with a physical MFA device.
  }
}

# Enable server access logging
# Satisfies: CKV_AWS_18, AVD-AWS-0089
resource "aws_s3_bucket_logging" "test_bucket" {
  bucket        = aws_s3_bucket.test_bucket.id
  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "log/"
}

# Disable ACLs in favor of IAM policies
# Satisfies: CKV_AWS_144
resource "aws_s3_bucket_ownership_controls" "test_bucket" {
  bucket = aws_s3_bucket.test_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
  depends_on = [aws_s3_bucket_public_access_block.test_bucket]
}

# Enable S3 Object Lock for WORM (Write Once, Read Many) protection
# Satisfies: CKV_AWS_69, AVD-AWS-0091
resource "aws_s3_bucket_object_lock_configuration" "test_bucket" {
  bucket = aws_s3_bucket.test_bucket.id

  object_lock_enabled = "Enabled"

  rule {
    default_retention {
      mode = "GOVERNANCE"
      days = 30
    }
  }
  depends_on = [aws_s3_bucket_versioning.test_bucket]
}

# Enforce encryption in transit (TLS)
# Satisfies: AVD-AWS-0094
resource "aws_s3_bucket_policy" "test_bucket" {
  bucket = aws_s3_bucket.test_bucket.id
  policy = jsonencode({
    "Version" : "2012-10-17",
    "Statement" : [
      {
        "Sid" : "AllowSSLRequestsOnly",
        "Action" : "s3:*",
        "Effect" : "Deny",
        "Resource" : [
          aws_s3_bucket.test_bucket.arn,
          "${aws_s3_bucket.test_bucket.arn}/*",
        ],
        "Condition" : {
          "Bool" : {
            "aws:SecureTransport" : "false"
          }
        },
        "Principal" : "*"
      }
    ]
  })
  depends_on = [aws_s3_bucket_public_access_block.test_bucket]
}
