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

# Use a random suffix to ensure the S3 bucket name is globally unique
resource "random_pet" "suffix" {
  length = 2
}

locals {
  # Name is based on the user request but made unique.
  bucket_name = "test-bucket-${random_pet.suffix.id}"
  log_bucket_name = "test-bucket-${random_pet.suffix.id}-logs"
  common_tags = {
    Terraform   = "true"
    Environment = "test"
  }
}

# --- Main S3 Bucket ---

resource "aws_s3_bucket" "main" {
  bucket = local.bucket_name
  tags   = local.common_tags

  # Security Control: Prevent accidental deletion of the bucket
  lifecycle {
    prevent_destroy = true
  }
}

# Security Control: Set a private ACL for the bucket.
# Note: The Public Access Block is the primary mechanism for access control.
resource "aws_s3_bucket_acl" "main" {
  bucket = aws_s3_bucket.main.id
  acl    = "private"
}

# Security Control: Enable versioning to keep a history of objects,
# which helps in recovery from accidental deletions or overwrites.
resource "aws_s3_bucket_versioning" "main" {
  bucket = aws_s3_bucket.main.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Security Control: Enforce server-side encryption for all objects at rest.
# Uses S3-managed keys (AES256) as requested.
# For enhanced security and control, consider using aws_kms_key and "aws:kms".
resource "aws_s3_bucket_server_side_encryption_configuration" "main" {
  bucket = aws_s3_bucket.main.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
    bucket_key_enabled = false # Not applicable for AES256
  }
}

# Security Control: Block all public access to the bucket.
# This is a critical security measure to prevent data leaks.
resource "aws_s3_bucket_public_access_block" "main" {
  bucket = aws_s3_bucket.main.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enable server access logging to a dedicated logging bucket.
resource "aws_s3_bucket_logging" "main" {
  bucket = aws_s3_bucket.main.id

  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "log/"
}


# --- S3 Bucket for Access Logs ---

# This bucket stores the access logs from the main S3 bucket.
# It must also be configured with strong security controls.
resource "aws_s3_bucket" "log_bucket" {
  bucket = local.log_bucket_name
  tags   = local.common_tags
}

# Security Control: Block all public access for the log bucket.
resource "aws_s3_bucket_public_access_block" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Security Control: Enforce server-side encryption for the log bucket.
resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Security Control: Enable versioning on the log bucket to prevent tampering.
resource "aws_s3_bucket_versioning" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Data source to construct the IAM policy for the S3 logging service.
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
    # Condition to ensure logs are only coming from the main bucket account owner
    condition {
      test     = "ArnLike"
      variable = "aws:SourceArn"
      values   = [aws_s3_bucket.main.arn]
    }
    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [aws_s3_bucket.main.owner]
    }
  }
}

# Security Control: Apply a resource-based policy to allow the S3 logging service
# to write logs to this bucket, following the principle of least privilege.
resource "aws_s3_bucket_policy" "log_bucket" {
  bucket = aws_s3_bucket.log_bucket.id
  policy = data.aws_iam_policy_document.log_bucket_policy.json
}
