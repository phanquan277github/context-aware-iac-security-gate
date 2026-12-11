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
  region = var.region
}

variable "region" {
  description = "The AWS region to deploy resources"
  type        = string
  default     = "us-west-2"
}

variable "kms_key_description" {
  description = "Description for the KMS key"
  type        = string
  default     = "Encryption key for S3 bucket"
}

variable "kms_key_deletion_window_in_days" {
  description = "Deletion window in days for the KMS key"
  type        = number
  default     = 30
}

variable "s3_bucket_name" {
  description = "Name of the S3 bucket"
  type        = string
}

resource "aws_kms_key" "encryption_key" {
  description             = var.kms_key_description
  deletion_window_in_days = var.kms_key_deletion_window_in_days
  enable_key_rotation     = true
}

resource "aws_s3_bucket" "example_bucket" {
  bucket = var.s3_bucket_name
}

resource "aws_s3_bucket_server_side_encryption_configuration" "example_bucket_encryption" {
  bucket = aws_s3_bucket.example_bucket.bucket

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "aws:kms"
      kms_master_key_id = aws_kms_key.encryption_key.arn
    }
  }
}

output "kms_key_arn" {
  description = "ARN of the KMS key"
  value       = aws_kms_key.encryption_key.arn
}

output "s3_bucket_name" {
  description = "Name of the S3 bucket"
  value       = aws_s3_bucket.example_bucket.bucket
}

output "s3_bucket_arn" {
  description = "ARN of the S3 bucket"
  value       = aws_s3_bucket.example_bucket.arn
}
