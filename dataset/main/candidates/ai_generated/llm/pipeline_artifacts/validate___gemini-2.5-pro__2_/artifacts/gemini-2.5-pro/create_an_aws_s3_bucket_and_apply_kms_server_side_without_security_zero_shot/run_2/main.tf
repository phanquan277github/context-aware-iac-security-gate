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
  description = "The display name for the KMS key alias. Must be unique in the account and region."
  default     = "s3/storage-bucket-key"
}

variable "kms_key_deletion_window_in_days" {
  type        = number
  description = "The waiting period, in days, before deleting the KMS key. Must be between 7 and 30."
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
  description             = "KMS key for S3 bucket server-side encryption"
  deletion_window_in_days = var.kms_key_deletion_window_in_days
  enable_key_rotation     = true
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

  tags = var.tags
}

resource "aws_kms_alias" "s3_bucket_key_alias" {
  name          = "alias/${var.kms_key_alias_name}"
  target_key_id = aws_kms_key.s3_bucket_key.id
}

resource "aws_s3_bucket" "storage_bucket" {
  bucket = var.bucket_name
  tags   = var.tags
}

resource "aws_s3_bucket_server_side_encryption_configuration" "storage_bucket_sse" {
  bucket = aws_s3_bucket.storage_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_bucket_key.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "storage_bucket_pab" {
  bucket = aws_s3_bucket.storage_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "storage_bucket_versioning" {
  bucket = aws_s3_bucket.storage_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

data "aws_caller_identity" "current" {}

output "s3_bucket_id" {
  description = "The ID (name) of the S3 bucket."
  value       = aws_s3_bucket.storage_bucket.id
}

output "s3_bucket_arn" {
  description = "The ARN of the S3 bucket."
  value       = aws_s3_bucket.storage_bucket.arn
}

output "s3_bucket_region" {
  description = "The AWS region where the S3 bucket is located."
  value       = aws_s3_bucket.storage_bucket.region
}

output "kms_key_id" {
  description = "The globally unique identifier for the KMS key."
  value       = aws_kms_key.s3_bucket_key.key_id
}

output "kms_key_arn" {
  description = "The Amazon Resource Name (ARN) of the KMS key."
  value       = aws_kms_key.s3_bucket_key.arn
}

output "kms_key_alias_name" {
  description = "The name of the KMS key alias."
  value       = aws_kms_alias.s3_bucket_key_alias.name
}
