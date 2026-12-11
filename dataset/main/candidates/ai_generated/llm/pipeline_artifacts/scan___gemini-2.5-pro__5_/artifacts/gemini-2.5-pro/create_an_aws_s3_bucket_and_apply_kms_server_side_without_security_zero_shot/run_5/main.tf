terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

variable "aws_region" {
  type        = string
  description = "The AWS region where resources will be created."
  default     = "us-east-1"
}

variable "bucket_name" {
  type        = string
  description = "The globally unique name for the S3 bucket."
}

variable "kms_key_deletion_window_in_days" {
  type        = number
  description = "The waiting period, in days, before a KMS key is permanently deleted."
  default     = 7
}

variable "tags" {
  type        = map(string)
  description = "A map of tags to apply to the resources."
  default = {
    "ManagedBy"   = "Terraform"
    "Project"     = "S3-KMS-Encryption"
    "Environment" = "Production"
  }
}

# KMS key for S3 bucket encryption
resource "aws_kms_key" "s3_kms_key" {
  description             = "KMS key for encrypting S3 bucket objects"
  deletion_window_in_days = var.kms_key_deletion_window_in_days
  enable_key_rotation     = true
  tags                    = var.tags
}

# Alias for the KMS key for easier identification
resource "aws_kms_alias" "s3_kms_key_alias" {
  name          = "alias/${var.bucket_name}-s3-key"
  target_key_id = aws_kms_key.s3_kms_key.key_id
}

# S3 bucket resource
resource "aws_s3_bucket" "this" {
  bucket = var.bucket_name
  tags   = var.tags
}

# Enforce server-side encryption using the created KMS key
resource "aws_s3_bucket_server_side_encryption_configuration" "this" {
  bucket = aws_s3_bucket.this.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_kms_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

# Enable versioning on the S3 bucket as a best practice
resource "aws_s3_bucket_versioning" "this" {
  bucket = aws_s3_bucket.this.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Block all public access to the S3 bucket as a security best practice
resource "aws_s3_bucket_public_access_block" "this" {
  bucket = aws_s3_bucket.this.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

output "s3_bucket_id" {
  description = "The name of the S3 bucket."
  value       = aws_s3_bucket.this.id
}

output "s3_bucket_arn" {
  description = "The ARN of the S3 bucket."
  value       = aws_s3_bucket.this.arn
}

output "s3_bucket_region" {
  description = "The AWS region of the S3 bucket."
  value       = aws_s3_bucket.this.region
}

output "kms_key_arn" {
  description = "The ARN of the KMS key used for S3 encryption."
  value       = aws_kms_key.s3_kms_key.arn
}

output "kms_key_alias_name" {
  description = "The alias name of the KMS key."
  value       = aws_kms_alias.s3_kms_key_alias.name
}
