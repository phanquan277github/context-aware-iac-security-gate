# ------------------------------------------------------------------------------
# Terraform Settings
# ------------------------------------------------------------------------------

terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

# ------------------------------------------------------------------------------
# Provider Configuration
# ------------------------------------------------------------------------------

provider "aws" {
  region = var.aws_region
}

# ------------------------------------------------------------------------------
# Variables
# ------------------------------------------------------------------------------

variable "aws_region" {
  type        = string
  description = "The AWS region where resources will be created."
  default     = "us-east-1"
}

variable "bucket_name" {
  type        = string
  description = "The globally unique name for the S3 bucket."
}

variable "kms_key_alias_name" {
  type        = string
  description = "The alias name for the KMS key (e.g., s3/my-bucket-key)."
  default     = "s3/encryption-key"
}

variable "tags" {
  type        = map(string)
  description = "A map of tags to apply to the resources."
  default = {
    Terraform   = "true"
    Environment = "production"
  }
}

# ------------------------------------------------------------------------------
# Resources
# ------------------------------------------------------------------------------

# KMS Key for S3 Bucket Encryption
resource "aws_kms_key" "s3_bucket_key" {
  description             = "KMS key for encrypting S3 bucket objects for ${var.bucket_name}"
  deletion_window_in_days = 10
  enable_key_rotation     = true
  tags                    = var.tags
}

# Alias for the KMS Key
resource "aws_kms_alias" "s3_bucket_key_alias" {
  name          = "alias/${var.kms_key_alias_name}"
  target_key_id = aws_kms_key.s3_bucket_key.id
}

# S3 Bucket Resource
resource "aws_s3_bucket" "this" {
  bucket = var.bucket_name
  tags   = var.tags
}

# S3 Bucket Server-Side Encryption Configuration
resource "aws_s3_bucket_server_side_encryption_configuration" "this" {
  bucket = aws_s3_bucket.this.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_bucket_key.arn
    }
    bucket_key_enabled = true
  }
}

# S3 Bucket Versioning Configuration
resource "aws_s3_bucket_versioning" "this" {
  bucket = aws_s3_bucket.this.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Block all public access to the S3 bucket
resource "aws_s3_bucket_public_access_block" "this" {
  bucket = aws_s3_bucket.this.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# ------------------------------------------------------------------------------
# Outputs
# ------------------------------------------------------------------------------

output "s3_bucket_id" {
  description = "The name (ID) of the S3 bucket."
  value       = aws_s3_bucket.this.id
}

output "s3_bucket_arn" {
  description = "The ARN of the S3 bucket."
  value       = aws_s3_bucket.this.arn
}

output "kms_key_id" {
  description = "The ID of the KMS key used for S3 encryption."
  value       = aws_kms_key.s3_bucket_key.id
}

output "kms_key_arn" {
  description = "The ARN of the KMS key used for S3 encryption."
  value       = aws_kms_key.s3_bucket_key.arn
}

output "kms_key_alias_name" {
  description = "The alias name of the KMS key."
  value       = aws_kms_alias.s3_bucket_key_alias.name
}
