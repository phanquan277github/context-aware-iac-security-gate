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

variable "s3_bucket_name" {
  type        = string
  description = "The name of the S3 bucket. Must be globally unique."
}

variable "kms_key_description" {
  type        = string
  description = "The description for the KMS key."
  default     = "KMS key for S3 bucket server-side encryption"
}

variable "kms_key_deletion_window_in_days" {
  type        = number
  description = "The waiting period in days before the KMS key is permanently deleted."
  default     = 10
}

resource "aws_kms_key" "s3_key" {
  description             = var.kms_key_description
  deletion_window_in_days = var.kms_key_deletion_window_in_days
  enable_key_rotation     = true

  tags = {
    Name = "${var.s3_bucket_name}-key"
  }
}

resource "aws_s3_bucket" "example" {
  bucket = var.s3_bucket_name
}

resource "aws_s3_bucket_server_side_encryption_configuration" "example" {
  bucket = aws_s3_bucket.example.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_key.arn
      sse_algorithm     = "aws:kms"
    }
  }
}

output "kms_key_id" {
  description = "The ID of the KMS key."
  value       = aws_kms_key.s3_key.id
}

output "kms_key_arn" {
  description = "The ARN of the KMS key."
  value       = aws_kms_key.s3_key.arn
}

output "s3_bucket_id" {
  description = "The ID (name) of the S3 bucket."
  value       = aws_s3_bucket.example.id
}

output "s3_bucket_arn" {
  description = "The ARN of the S3 bucket."
  value       = aws_s3_bucket.example.arn
}

output "s3_bucket_encryption_algorithm" {
  description = "The server-side encryption algorithm used by the S3 bucket."
  value       = aws_s3_bucket_server_side_encryption_configuration.example.rule[0].apply_server_side_encryption_by_default[0].sse_algorithm
}
