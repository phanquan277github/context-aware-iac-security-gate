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
  region = "us-east-1" # Specify your desired AWS region
}

# Use a random suffix to ensure the S3 bucket name is globally unique.
resource "random_pet" "suffix" {
  length = 2
}

# Centralized and consistent tagging strategy
locals {
  tags = {
    Terraform   = "true"
    Environment = "production"
    ManagedBy   = "Terraform"
  }
}

# KMS Customer-Managed Key for S3 bucket encryption.
# Using a CMK provides more granular control and auditing capabilities.
resource "aws_kms_key" "s3_key" {
  description             = "KMS key for S3 bucket encryption"
  deletion_window_in_days = 10
  enable_key_rotation     = true # Security Best Practice: Enable automatic key rotation.

  tags = local.tags
}

# S3 bucket for storing access logs from the main bucket.
# It is a best practice to store logs in a separate, dedicated bucket.
resource "aws_s3_bucket" "log_bucket" {
  bucket = "my-s3-access-logs-${random_pet.suffix.id}"

  tags = local.tags
}

# Enforce private access control for the logging bucket.
resource "aws_s3_bucket_acl" "log_bucket_acl" {
  bucket = aws_s3_bucket.log_bucket.id
  acl    = "log-delivery-write"
}

# Enforce server-side encryption for the logging bucket.
resource "aws_s3_bucket_server_side_encryption_configuration" "log_bucket_encryption" {
  bucket = aws_s3_bucket.log_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Block all public access for the logging bucket.
resource "aws_s3_bucket_public_access_block" "log_bucket_pab" {
  bucket = aws_s3_bucket.log_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# The main S3 bucket as requested.
resource "aws_s3_bucket" "main" {
  # The requested name 'my_bucket' is not globally unique. A random suffix is added.
  bucket = "my-bucket-${random_pet.suffix.id}"

  tags = local.tags
}

# Explicitly set the ACL to private.
resource "aws_s3_bucket_acl" "main_acl" {
  bucket = aws_s3_bucket.main.id
  acl    = "private"
}

# Enable versioning to protect against accidental deletion or modification.
resource "aws_s3_bucket_versioning" "main_versioning" {
  bucket = aws_s3_bucket.main.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Configure server-side encryption using the customer-managed KMS key.
resource "aws_s3_bucket_server_side_encryption_configuration" "main_encryption" {
  bucket = aws_s3_bucket.main.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true # Reduces KMS costs by using a bucket-level key.
  }
}

# Block all public access as a primary security control.
resource "aws_s3_bucket_public_access_block" "main_pab" {
  bucket = aws_s3_bucket.main.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enable access logging for security monitoring and auditing.
resource "aws_s3_bucket_logging" "main_logging" {
  bucket = aws_s3_bucket.main.id

  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "logs/"
}

# S3 bucket policy to deny access from a specific IP address.
resource "aws_s3_bucket_policy" "main_policy" {
  bucket = aws_s3_bucket.main.id

  # Using jsonencode to construct the policy document.
  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "DenyAccessFromSpecificIP"
    Statement = [
      {
        Sid       = "IPAllow"
        Effect    = "Deny"
        Principal = "*" # Deny applies to everyone if the condition is met.
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.main.arn,
          "${aws_s3_bucket.main.arn}/*",
        ]
        Condition = {
          IpAddress = {
            # NOTE: Replace this placeholder IP with the actual IP address to deny.
            "aws:SourceIp" = "192.0.2.1/32"
          }
        }
      }
    ]
  })
}
