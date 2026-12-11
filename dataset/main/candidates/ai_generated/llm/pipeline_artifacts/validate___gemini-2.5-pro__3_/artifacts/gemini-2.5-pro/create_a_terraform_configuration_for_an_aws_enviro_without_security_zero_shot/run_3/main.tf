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

variable "kms_key_deletion_window_in_days" {
  type        = number
  description = "The waiting period, in days, before deleting the KMS key."
  default     = 7
}

variable "s3_bucket_name" {
  type        = string
  description = "The name of the S3 bucket. Must be globally unique."
}

resource "aws_kms_key" "s3_bucket_key" {
  description             = "KMS key for S3 bucket server-side encryption"
  deletion_window_in_days = var.kms_key_deletion_window_in_days
  enable_key_rotation     = true
}

resource "aws_s3_bucket" "main" {
  bucket = var.s3_bucket_name
}

resource "aws_s3_bucket_server_side_encryption_configuration" "main_sse" {
  bucket = aws_s3_bucket.main.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_bucket_key.arn
      sse_algorithm     = "aws:kms"
    }
  }
}

output "kms_key_arn" {
  description = "The Amazon Resource Name (ARN) of the KMS key."
  value       = aws_kms_key.s3_bucket_key.arn
}

output "kms_key_id" {
  description = "The globally unique identifier for the KMS key."
  value       = aws_kms_key.s3_bucket_key.id
}

output "s3_bucket_id" {
  description = "The name of the S3 bucket."
  value       = aws_s3_bucket.main.id
}

output "s3_bucket_arn" {
  description = "The ARN of the S3 bucket."
  value       = aws_s3_bucket.main.arn
}

output "s3_bucket_region" {
  description = "The AWS region this S3 bucket resides in."
  value       = aws_s3_bucket.main.region
}
