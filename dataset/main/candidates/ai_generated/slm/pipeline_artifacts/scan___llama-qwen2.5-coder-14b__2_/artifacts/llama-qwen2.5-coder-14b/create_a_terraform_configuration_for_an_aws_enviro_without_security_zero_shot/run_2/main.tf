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
  region = "us-west-2"  # Specify your desired AWS region
}

variable "kms_key_description" {
  type        = string
  description = "Description for the KMS key"
  default     = "My KMS Key for S3 Encryption"
}

variable "kms_key_deletion_window_in_days" {
  type        = number
  description = "Deletion window in days for the KMS key"
  default     = 30
}

variable "s3_bucket_name" {
  type        = string
  description = "Name of the S3 bucket"
  default     = "my-secure-s3-bucket"
}

resource "aws_kms_key" "s3_encryption_key" {
  description             = var.kms_key_description
  deletion_window_in_days = var.kms_key_deletion_window_in_days
  enable_key_rotation     = true
}

resource "aws_s3_bucket" "secure_bucket" {
  bucket = var.s3_bucket_name
  acl    = "private"
}

resource "aws_s3_bucket_server_side_encryption_configuration" "bucket_encryption" {
  bucket = aws_s3_bucket.secure_bucket.bucket

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "aws:kms"
      kms_master_key_id = aws_kms_key.s3_encryption_key.arn
    }
  }
}

output "s3_bucket_name" {
  description = "Name of the created S3 bucket"
  value       = aws_s3_bucket.secure_bucket.bucket
}

output "kms_key_arn" {
  description = "ARN of the KMS key used for encryption"
  value       = aws_kms_key.s3_encryption_key.arn
}
