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
  description = "The name of the S3 bucket. Must be globally unique."
}

variable "kms_key_alias_name" {
  type        = string
  description = "The alias name for the KMS key."
  default     = "alias/s3/default-key"
}

variable "kms_key_deletion_window_in_days" {
  type        = number
  description = "The waiting period, in days, before a KMS key is permanently deleted."
  default     = 10
  validation {
    condition     = var.kms_key_deletion_window_in_days >= 7 && var.kms_key_deletion_window_in_days <= 30
    error_message = "The deletion window must be between 7 and 30 days."
  }
}

variable "tags" {
  type        = map(string)
  description = "A map of tags to apply to the created resources."
  default     = {}
}

resource "aws_kms_key" "s3_bucket_key" {
  description             = "KMS key for encrypting the S3 bucket: ${var.bucket_name}"
  deletion_window_in_days = var.kms_key_deletion_window_in_days
  enable_key_rotation     = true

  tags = var.tags
}

resource "aws_kms_alias" "s3_bucket_key" {
  name          = var.kms_key_alias_name
  target_key_id = aws_kms_key.s3_bucket_key.id
}

resource "aws_s3_bucket" "this" {
  bucket = var.bucket_name
  tags   = var.tags
}

resource "aws_s3_bucket_server_side_encryption_configuration" "this" {
  bucket = aws_s3_bucket.this.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_bucket_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_versioning" "this" {
  bucket = aws_s3_bucket.this.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_public_access_block" "this" {
  bucket = aws_s3_bucket.this.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

output "s3_bucket_id" {
  description = "The name/ID of the S3 bucket."
  value       = aws_s3_bucket.this.id
}

output "s3_bucket_arn" {
  description = "The ARN of the S3 bucket."
  value       = aws_s3_bucket.this.arn
}

output "s3_bucket_region" {
  description = "The AWS region where the S3 bucket is located."
  value       = aws_s3_bucket.this.region
}

output "kms_key_id" {
  description = "The ID of the KMS key."
  value       = aws_kms_key.s3_bucket_key.id
}

output "kms_key_arn" {
  description = "The ARN of the KMS key."
  value       = aws_kms_key.s3_bucket_key.arn
}

output "kms_key_alias_name" {
  description = "The alias name of the KMS key."
  value       = aws_kms_alias.s3_bucket_key.name
}

output "kms_key_alias_arn" {
  description = "The alias ARN of the KMS key."
  value       = aws_kms_alias.s3_bucket_key.arn
}
