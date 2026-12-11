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
  description = "A unique name for the S3 bucket."
  type        = string
}

variable "kms_key_alias_name" {
  description = "The display name for the KMS key."
  type        = string
  default     = "alias/s3-encryption-key"
}

# Create a KMS key for S3 bucket encryption
resource "aws_kms_key" "main" {
  description             = "KMS key for S3 bucket server-side encryption"
  deletion_window_in_days = 7
  enable_key_rotation     = true

  tags = {
    Name = var.kms_key_alias_name
  }
}

# Create an alias for the KMS key
resource "aws_kms_alias" "main" {
  name          = var.kms_key_alias_name
  target_key_id = aws_kms_key.main.key_id
}

# Create the S3 bucket
resource "aws_s3_bucket" "main" {
  bucket = var.bucket_name

  tags = {
    Name = var.bucket_name
  }
}

# Apply server-side encryption configuration to the S3 bucket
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

output "s3_bucket_id" {
  description = "The ID (name) of the S3 bucket."
  value       = aws_s3_bucket.main.id
}

output "s3_bucket_arn" {
  description = "The ARN of the S3 bucket."
  value       = aws_s3_bucket.main.arn
}

output "kms_key_arn" {
  description = "The ARN of the KMS key used for encryption."
  value       = aws_kms_key.main.arn
}

output "kms_key_alias_name" {
  description = "The alias name of the KMS key."
  value       = aws_kms_alias.main.name
}
