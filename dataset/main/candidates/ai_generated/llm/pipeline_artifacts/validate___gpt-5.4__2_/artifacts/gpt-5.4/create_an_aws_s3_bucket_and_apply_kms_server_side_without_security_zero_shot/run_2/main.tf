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

data "aws_caller_identity" "current" {}

locals {
  bucket_name = var.bucket_name != "" ? var.bucket_name : "${var.bucket_name_prefix}-${data.aws_caller_identity.current.account_id}"
}

resource "aws_kms_key" "s3" {
  description             = "KMS key for S3 server-side encryption"
  deletion_window_in_days = var.kms_deletion_window_in_days
  enable_key_rotation     = true
}

resource "aws_kms_alias" "s3" {
  name          = "alias/${var.kms_alias_name}"
  target_key_id = aws_kms_key.s3.key_id
}

resource "aws_s3_bucket" "this" {
  bucket = local.bucket_name

  tags = var.tags
}

resource "aws_s3_bucket_server_side_encryption_configuration" "this" {
  bucket = aws_s3_bucket.this.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3.arn
      sse_algorithm     = "aws:kms"
    }

    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "this" {
  bucket = aws_s3_bucket.this.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
}

variable "bucket_name" {
  description = "Explicit name for the S3 bucket. If empty, bucket_name_prefix and account ID will be used."
  type        = string
  default     = ""
}

variable "bucket_name_prefix" {
  description = "Prefix used to generate the S3 bucket name when bucket_name is not provided."
  type        = string
  default     = "example-secure-bucket"
}

variable "kms_alias_name" {
  description = "Alias name for the KMS key without the alias/ prefix."
  type        = string
  default     = "s3-bucket-key"
}

variable "kms_deletion_window_in_days" {
  description = "Waiting period, specified in number of days, before AWS KMS deletes the KMS key."
  type        = number
  default     = 30
}

variable "tags" {
  description = "Tags to apply to created resources."
  type        = map(string)
  default     = {}
}

output "s3_bucket_id" {
  description = "ID of the S3 bucket."
  value       = aws_s3_bucket.this.id
}

output "s3_bucket_arn" {
  description = "ARN of the S3 bucket."
  value       = aws_s3_bucket.this.arn
}

output "kms_key_arn" {
  description = "ARN of the KMS key used for S3 server-side encryption."
  value       = aws_kms_key.s3.arn
}

output "kms_key_alias" {
  description = "Alias of the KMS key used for S3 server-side encryption."
  value       = aws_kms_alias.s3.name
}
