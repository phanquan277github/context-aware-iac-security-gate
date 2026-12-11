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
  description = "The AWS region to create resources in."
  type        = string
  default     = "us-east-1"
}

variable "bucket_name" {
  description = "The name of the S3 bucket. Must be globally unique."
  type        = string
}

variable "kms_key_description" {
  description = "The description for the KMS key used for S3 bucket encryption."
  type        = string
  default     = "KMS key for S3 bucket server-side encryption"
}

variable "kms_key_deletion_window_in_days" {
  description = "The waiting period, in days, before deleting the KMS key. Must be between 7 and 30."
  type        = number
  default     = 10
}

resource "aws_kms_key" "s3_bucket_key" {
  description             = var.kms_key_description
  deletion_window_in_days = var.kms_key_deletion_window_in_days
  enable_key_rotation     = true
}

resource "aws_s3_bucket" "main" {
  bucket = var.bucket_name
}

resource "aws_s3_bucket_server_side_encryption_configuration" "main" {
  bucket = aws_s3_bucket.main.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_bucket_key.arn
    }
  }
}

output "s3_bucket_id" {
  description = "The ID (name) of the S3 bucket."
  value       = aws_s3_bucket.main.id
}

output "s3_bucket_arn" {
  description = "The ARN of the S3 bucket."
  value       = aws_s3_bucket.main.arn
}

output "kms_key_id" {
  description = "The ID of the KMS key."
  value       = aws_kms_key.s3_bucket_key.id
}

output "kms_key_arn" {
  description = "The ARN of the KMS key."
  value       = aws_kms_key.s3_bucket_key.arn
}
