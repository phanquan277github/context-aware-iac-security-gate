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
}

provider "aws" {
  region = "us-east-1"
}

data "aws_caller_identity" "current" {}

resource "random_pet" "suffix" {
  length = 2
}

# CKV_AWS_7, CKV_AWS_33, AVD-AWS-0039, AVD-AWS-0065
# KMS Key for S3 encryption with rotation and a restrictive policy.
resource "aws_kms_key" "s3_kms_key" {
  description             = "KMS key for secure S3 bucket encryption"
  deletion_window_in_days = 10
  enable_key_rotation     = true
  tags = {
    Name = "s3-secure-kms-key"
  }
  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "kms-key-policy"
    Statement = [
      {
        Sid    = "Enable IAM User Permissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      },
    ]
  })
}

# A separate, secure bucket for storing access logs.
resource "aws_s3_bucket" "s3_log_bucket" {
  bucket = "secure-app-logs-${random_pet.suffix.id}"
}

# Secure configuration for the log bucket.
resource "aws_s3_bucket_server_side_encryption_configuration" "s3_log_bucket_sse" {
  bucket = aws_s3_bucket.s3_log_bucket.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_kms_key.arn
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_versioning" "s3_log_bucket_versioning" {
  bucket = aws_s3_bucket.s3_log_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_public_access_block" "s3_log_bucket_pab" {
  bucket = aws_s3_bucket.s3_log_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_ownership_controls" "s3_log_bucket_oc" {
  bucket = aws_s3_bucket.s3_log_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# The primary, secure S3 bucket.
resource "aws_s3_bucket" "secure_bucket" {
  bucket = "secure-app-data-${random_pet.suffix.id}"
}

# CKV_AWS_19, CKV2_AWS_67, AVD-AWS-0088
# Enforce server-side encryption using the customer-managed KMS key.
resource "aws_s3_bucket_server_side_encryption_configuration" "secure_bucket_sse" {
  bucket = aws_s3_bucket.secure_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_kms_key.arn
    }
    bucket_key_enabled = true
  }
}

# CKV_AWS_53, CKV_AWS_54, CKV_AWS_55, CKV_AWS_56, CKV2_AWS_6, AVD-AWS-0086, AVD-AWS-0087
# Block all public access to the bucket.
resource "aws_s3_bucket_public_access_block" "secure_bucket_pab" {
  bucket = aws_s3_bucket.secure_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# CKV_AWS_20: Disabling ACLs is the most secure method to prevent public access via ACLs.
resource "aws_s3_bucket_ownership_controls" "secure_bucket_oc" {
  bucket = aws_s3_bucket.secure_bucket.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# CKV_AWS_21, AVD-AWS-0090
# Enable versioning for data protection and recovery.
resource "aws_s3_bucket_versioning" "secure_bucket_versioning" {
  bucket = aws_s3_bucket.secure_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# CKV_AWS_18, CKV2_AWS_62, AVD-AWS-0089
# Enable access logging for security monitoring and auditing.
resource "aws_s3_bucket_logging" "secure_bucket_logging" {
  bucket = aws_s3_bucket.secure_bucket.id

  target_bucket = aws_s3_bucket.s3_log_bucket.id
  target_prefix = "log/"
}
