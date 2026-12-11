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
  description = "AWS region for all resources"
  type        = string
  default     = "us-east-1"
}

variable "bucket_name" {
  description = "Unique name for the S3 bucket"
  type        = string
}

variable "kms_key_deletion_window_days" {
  description = "Number of days to wait before deleting the KMS key"
  type        = number
  default     = 10
}

variable "kms_key_description" {
  description = "Description for the KMS key used for S3 encryption"
  type        = string
  default     = "KMS key for S3 bucket server-side encryption"
}

# Create a KMS key for S3 bucket encryption
resource "aws_kms_key" "s3_key" {
  description             = var.kms_key_description
  deletion_window_in_days = var.kms_key_deletion_window_days
  enable_key_rotation     = true

  tags = {
    Name = "${var.bucket_name}-s3-key"
  }
}

# Create the S3 bucket
resource "aws_s3_bucket" "main" {
  bucket = var.bucket_name

  tags = {
    Name = var.bucket_name
  }
}

# Apply server-side encryption settings to the S3 bucket
resource "aws_s3_bucket_server_side_encryption_configuration" "main" {
  bucket = aws_s3_bucket.main.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_key.arn
    }
    bucket_key_enabled = true
  }
}

output "kms_key_arn" {
  description = "The ARN of the KMS key"
  value       = aws_kms_key.s3_key.arn
}

output "s3_bucket_id" {
  description = "The ID (name) of the S3 bucket"
  value       = aws_s3_bucket.main.id
}

output "s3_bucket_arn" {
  description = "The ARN of the S3 bucket"
  value       = aws_s3_bucket.main.arn
}
