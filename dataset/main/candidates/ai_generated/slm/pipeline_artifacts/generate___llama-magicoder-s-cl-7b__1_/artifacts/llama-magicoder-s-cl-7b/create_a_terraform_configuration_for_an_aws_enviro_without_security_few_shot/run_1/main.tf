Terraform {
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
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
}

variable "kms_description" {
  description = "Description of the KMS key"
  type        = string
  default     = "KMS for S3 Encryption"
}

variable "kms_deletion_window_in_days" {
  description = "Deletion window in days for the KMS key"
  type        = number
  default     = 30
}

variable "bucket_name" {
  description = "Name of the S3 bucket"
  type        = string
}

resource "aws_kms_key" "main" {
  description = var.kms_description

  deletion_window_in_days = var.kms_deletion_window_in_days
}

resource "aws_s3_bucket" "main" {
  bucket = var.bucket_name

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "aws:kms"
        kms_master_key_id = aws_kms_key.main.arn
      }
    }
  }
}

output "kms_key_arn" {
  description = "ARN of the KMS key"
  value       = aws_kms_key.main.arn
}

output "s3_bucket_arn" {
  description = "ARN of the S3 bucket"
  value       = aws_s3_bucket.main.arn
}

resource "aws_kms_alias" "main" {
  name          = "alias/my-s3-kms-key"
  target_key_id = aws_kms_key.main.key_id
}
<|im_end|>
