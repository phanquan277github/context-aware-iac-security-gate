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
  description = "AWS region for resources."
  type        = string
  default     = "us-east-1"
}

variable "kms_key_description" {
  description = "Description for the KMS key."
  type        = string
}

variable "kms_deletion_window_in_days" {
  description = "Waiting period, specified in number of days, before AWS KMS deletes the KMS key."
  type        = number
}

variable "s3_bucket_name" {
  description = "Name of the S3 bucket."
  type        = string
}

locals {
  sse_algorithm = "aws:kms"
}

resource "aws_kms_key" "s3_encryption" {
  description             = var.kms_key_description
  deletion_window_in_days = var.kms_deletion_window_in_days
}

resource "aws_s3_bucket" "bucket" {
  bucket = var.s3_bucket_name
}

resource "aws_s3_bucket_server_side_encryption_configuration" "bucket_encryption" {
  bucket = aws_s3_bucket.bucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_encryption.arn
      sse_algorithm     = local.sse_algorithm
    }
  }
}

output "kms_key_arn" {
  description = "ARN of the KMS key used for S3 bucket encryption."
  value       = aws_kms_key.s3_encryption.arn
}

output "s3_bucket_id" {
  description = "ID of the S3 bucket."
  value       = aws_s3_bucket.bucket.id
}

output "s3_bucket_arn" {
  description = "ARN of the S3 bucket."
  value       = aws_s3_bucket.bucket.arn
}
