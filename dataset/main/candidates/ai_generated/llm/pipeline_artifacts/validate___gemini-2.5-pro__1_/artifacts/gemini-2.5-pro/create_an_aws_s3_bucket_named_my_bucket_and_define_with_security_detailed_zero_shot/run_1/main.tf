terraform {
  required_version = ">= 1.5.0"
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

variable "bucket_prefix" {
  description = "The prefix for the S3 bucket name."
  type        = string
  default     = "my-bucket"
}

variable "denied_ip_address" {
  description = "The IPv4 address (in CIDR notation) to deny access from."
  type        = string
  default     = "8.8.8.8/32"
}

locals {
  # Common tags for all resources for identification and cost allocation
  common_tags = {
    Terraform   = "true"
    Environment = "production"
    ManagedBy   = "Terraform"
  }
}

# Use a random suffix to ensure the S3 bucket name is globally unique.
resource "random_string" "suffix" {
  length  = 8
  special = false
  upper   = false
}

# KMS Customer Managed Key (CMK) for encrypting all data at rest.
# This is a mandatory requirement for many compliance checks.
resource "aws_kms_key" "s3_cmk" {
  description             = "KMS CMK for S3 bucket encryption"
  deletion_window_in_days = 10
  enable_key_rotation     = true # CKV_AWS_33, AVD-AWS-0065: Ensures KMS key is rotated
  tags                    = local.common_tags
}

resource "aws_kms_alias" "s3_cmk_alias" {
  name          = "alias/s3-secure-bucket-key"
  target_key_id = aws_kms_key.s3_cmk.key_id
}

# A dedicated S3 bucket to store access logs for the primary bucket.
# This bucket must also be secure.
resource "aws_s3_bucket" "logs" {
  bucket = "${var.bucket_prefix}-logs-${random_string.suffix.result}"
  tags   = local.common_tags
}

resource "aws_s3_bucket_acl" "logs" {
  bucket = aws_s3_bucket.logs.id
  acl    = "log-delivery-write" # Required for S3 to write logs
}

resource "aws_s3_bucket_versioning" "logs" {
  bucket = aws_s3_bucket.logs.id
  versioning_configuration {
    status = "Enabled" # AVD-AWS-0094: Versioning enabled
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "logs" {
  bucket = aws_s3_bucket.logs.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms" # CKV_AWS_19: Encryption enabled
      kms_master_key_id = aws_kms_key.s3_cmk.arn # CKV_AWS_145, AVD-AWS-0087: Using CMK
    }
  }
}

resource "aws_s3_bucket_public_access_block" "logs" {
  bucket = aws_s3_bucket.logs.id

  # CKV2_AWS_6, AVD-AWS-0090, AVD-AWS-0093: Block all public access
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# The primary S3 bucket requested by the user.
resource "aws_s3_bucket" "main" {
  bucket = "${var.bucket_prefix}-${random_string.suffix.result}"
  tags   = local.common_tags
}

resource "aws_s3_bucket_acl" "main" {
  bucket = aws_s3_bucket.main.id
  acl    = "private" # AVD-AWS-0086: Bucket is not public
}

# CKV_AWS_18, AVD-AWS-0089: Enable server access logging.
resource "aws_s3_bucket_logging" "main" {
  bucket        = aws_s3_bucket.main.id
  target_bucket = aws_s3_bucket.logs.id
  target_prefix = "log/"
}

# AVD-AWS-0094: Enable versioning to protect against accidental deletion/overwrite.
resource "aws_s3_bucket_versioning" "main" {
  bucket = aws_s3_bucket.main.id
  versioning_configuration {
    status = "Enabled"
  }
}

# CKV_AWS_19, CKV_AWS_145, AVD-AWS-0087, AVD-AWS-0088: Enforce server-side encryption using a CMK.
resource "aws_s3_bucket_server_side_encryption_configuration" "main" {
  bucket = aws_s3_bucket.main.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_cmk.arn
    }
    bucket_key_enabled = true # Reduces costs by using a bucket-level key from KMS
  }
}

# CKV2_AWS_6, AVD-AWS-0090, AVD-AWS-0093: Block all public access at the bucket level.
resource "aws_s3_bucket_public_access_block" "main" {
  bucket                  = aws_s3_bucket.main.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# The bucket policy as requested, with an additional statement to enforce TLS.
# AVD-AWS-0132: Enforce encryption in transit.
resource "aws_s3_bucket_policy" "main" {
  bucket = aws_s3_bucket.main.id
  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "DenyIPAndEnforceTLS"
    Statement = [
      {
        Sid       = "DenyAccessFromSpecificIP"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.main.arn,
          "${aws_s3_bucket.main.arn}/*",
        ]
        Condition = {
          IpAddress = {
            "aws:SourceIp" = var.denied_ip_address
          }
        }
      },
      {
        Sid       = "EnforceTLSTransport"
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
      }
    ]
  })
}
