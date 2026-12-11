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
  description = "The description for the KMS key"
  type        = string
}

variable "kms_deletion_window_in_days" {
  description = "The deletion window in days for the KMS key"
  type        = number
}

variable "s3_bucket_name" {
  description = "The name of the S3 bucket"
  type        = string
}

resource "aws_kms_key" "example_key" {
  description             = var.kms_key_description
  deletion_window_in_days = var.kms_deletion_window_in_days
  enable_key_rotation     = true
}

resource "aws_s3_bucket" "example_bucket" {
  bucket = var.s3_bucket_name
  acl    = "private"
}

resource "aws_s3_bucket_server_side_encryption_configuration" "example_bucket_encryption" {
  bucket = aws_s3_bucket.example_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "aws:kms"
      kms_master_key_id = aws_kms_key.example_key.arn
    }
  }
}

output "kms_key_arn" {
  description = "The ARN of the created KMS key"
  value       = aws_kms_key.example_key.arn
}

output "s3_bucket_name" {
  description = "The name of the created S3 bucket"
  value       = aws_s3_bucket.example_bucket.bucket
}

output "s3_bucket_arn" {
  description = "The ARN of the created S3 bucket"
  value       = aws_s3_bucket.example_bucket.arn
}
