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
  description = "AWS region for all resources."
  type        = string
  default     = "us-east-1"
}

variable "bucket_name" {
  description = "The name for the S3 bucket. Must be globally unique."
  type        = string
}

variable "kms_key_description" {
  description = "Description for the KMS key used for S3 encryption."
  type        = string
  default     = "KMS key for S3 bucket server-side encryption"
}

variable "kms_key_deletion_window_days" {
  description = "The waiting period in days before the KMS key is permanently deleted."
  type        = number
  default     = 10
}

# Create a customer-managed KMS key for encryption
resource "aws_kms_key" "main" {
  description             = var.kms_key_description
  deletion_window_in_days = var.kms_key_deletion_window_days
  enable_key_rotation     = true

  tags = {
    Name        = "${var.bucket_name}-s3-key"
    Environment = "production"
  }
}

# Create the S3 bucket
resource "aws_s3_bucket" "main" {
  bucket = var.bucket_name

  tags = {
    Name        = var.bucket_name
    Environment = "production"
  }
}

# Configure server-side encryption on the S3 bucket
resource "aws_s3_bucket_server_side_encryption_configuration" "main" {
  bucket = aws_s3_bucket.main.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.main.arn
      sse_algorithm     = "aws:kms"
    }
    bucket_key_enabled = true
  }
}

output "kms_key_arn" {
  description = "The ARN of the KMS key."
  value       = aws_kms_key.main.arn
}

output "s3_bucket_id" {
  description = "The ID (name) of the S3 bucket."
  value       = aws_s3_bucket.main.id
}

output "s3_bucket_arn" {
  description = "The ARN of the S3 bucket."
  value       = aws_s3_bucket.main.arn
}
