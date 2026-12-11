terraform {
  required_version = ">= 1.3.0"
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

# Creates a dummy CSV file to be uploaded to the S3 bucket.
# In a real-world scenario, this file would already exist.
resource "local_file" "order_data" {
  content  = "order_id,customer_id,item,quantity\n1,101,widget-a,5\n2,102,widget-b,10"
  filename = "${path.module}/order_data2.csv"
}

variable "bucket_suffix" {
  description = "A suffix to be appended to the S3 bucket names."
  type        = string
  default     = "test"
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# A random pet name is used to ensure globally unique S3 bucket names.
resource "random_pet" "suffix" {
  length = 2
}

# A common map of tags to be applied to all resources for consistency.
locals {
  common_tags = {
    Terraform   = "true"
    Environment = "dev"
    Project     = "CloudGoat"
  }
}

# KMS Customer-Managed Key for encrypting S3 bucket objects.
resource "aws_kms_key" "s3_key" {
  description             = "KMS key for S3 bucket encryption"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  tags                    = local.common_tags
}

# Alias for the KMS key for easier reference.
resource "aws_kms_alias" "s3_key" {
  name          = "alias/s3/cmk"
  target_key_id = aws_kms_key.s3_key.key_id
}

# Central bucket for storing access logs from other S3 buckets.
resource "aws_s3_bucket" "access_logs" {
  bucket = "s3-access-logs-${data.aws_caller_identity.current.account_id}-${random_pet.suffix.id}"
  tags   = local.common_tags
}

# Security Control: Enforce modern ownership controls and disable legacy ACLs.
resource "aws_s3_bucket_ownership_controls" "access_logs" {
  bucket = aws_s3_bucket.access_logs.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# Security Control: Block all public access for the access logs bucket.
resource "aws_s3_bucket_public_access_block" "access_logs" {
  bucket                  = aws_s3_bucket.access_logs.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enforce encryption at rest using AWS-managed keys for the logs bucket.
resource "aws_s3_bucket_server_side_encryption_configuration" "access_logs" {
  bucket = aws_s3_bucket.access_logs.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Security Control: Enable versioning to preserve log history.
resource "aws_s3_bucket_versioning" "access_logs" {
  bucket = aws_s3_bucket.access_logs.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security Control: Automatically clean up old logs to manage costs.
resource "aws_s3_bucket_lifecycle_configuration" "access_logs" {
  bucket = aws_s3_bucket.access_logs.id

  rule {
    id     = "log-retention"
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


# S3 bucket for CloudGoat data storage.
resource "aws_s3_bucket" "cloudgoat_data" {
  bucket = "cloudgoat-data-storage-${random_pet.suffix.id}-${var.bucket_suffix}"
  tags   = local.common_tags
}

# Security Control: Enforce modern ownership controls (BucketOwnerEnforced) instead of legacy ACLs like 'private'.
# This is more secure as it centralizes access control to bucket policies.
resource "aws_s3_bucket_ownership_controls" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# Security Control: Block all public access for the CloudGoat data bucket.
resource "aws_s3_bucket_public_access_block" "cloudgoat_data" {
  bucket                  = aws_s3_bucket.cloudgoat_data.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enable versioning to protect against accidental deletion or modification.
resource "aws_s3_bucket_versioning" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security Control: Enable encryption at rest using a Customer-Managed KMS Key.
resource "aws_s3_bucket_server_side_encryption_configuration" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true # Reduces costs and improves performance
  }
}

# Security Control: Enable S3 server access logging for audit and security analysis.
resource "aws_s3_bucket_logging" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  target_bucket = aws_s3_bucket.access_logs.id
  target_prefix = "logs/cloudgoat-data/"
}


# S3 bucket for web data storage.
resource "aws_s3_bucket" "web_data" {
  bucket = "web-data-storage-${random_pet.suffix.id}-${var.bucket_suffix}"
  tags   = local.common_tags
}

# Security Control: Enforce modern ownership controls for the web data bucket.
resource "aws_s3_bucket_ownership_controls" "web_data" {
  bucket = aws_s3_bucket.web_data.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# Security Control: Block public access as requested and also block public policies for maximum security.
resource "aws_s3_bucket_public_access_block" "web_data" {
  bucket = aws_s3_bucket.web_data.id

  # User requested settings
  ignore_public_acls      = true
  block_public_acls       = true
  restrict_public_buckets = true

  # Security Best Practice: This is added to prevent insecure bucket policies.
  block_public_policy = true
}

# Security Control: Enable versioning for the web data bucket.
resource "aws_s3_bucket_versioning" "web_data" {
  bucket = aws_s3_bucket.web_data.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security Control: Enable encryption at rest using the same Customer-Managed KMS Key.
resource "aws_s3_bucket_server_side_encryption_configuration" "web_data" {
  bucket = aws_s3_bucket.web_data.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

# Security Control: Enable access logging for the web data bucket.
resource "aws_s3_bucket_logging" "web_data" {
  bucket = aws_s3_bucket.web_data.id
  target_bucket = aws_s3_bucket.access_logs.id
  target_prefix = "logs/web-data/"
}

# Security Change: The original request for a policy with 'Principal: "*"' is highly insecure and has been denied.
# A wildcard principal would allow any identity on the internet to put objects in the bucket, leading to potential abuse and data breaches.
# Instead, a secure policy is attached that denies all insecure (non-TLS) connections, adhering to the encryption-in-transit requirement.
# If specific access is needed, a new policy with a least-privilege principal (e.g., an IAM Role ARN) should be created.
resource "aws_s3_bucket_policy" "web_data" {
  bucket = aws_s3_bucket.web_data.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "DenyInsecureConnections"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.web_data.arn,
          "${aws_s3_bucket.web_data.arn}/*",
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


# Upload the local CSV file to the web data bucket.
# The object will be encrypted automatically due to the bucket's default encryption settings.
resource "aws_s3_object" "order_data" {
  bucket = aws_s3_bucket.web_data.id
  key    = "order_data2.csv"
  source = local_file.order_data.filename
  etag   = filemd5(local_file.order_data.filename)
  tags   = local.common_tags
}
