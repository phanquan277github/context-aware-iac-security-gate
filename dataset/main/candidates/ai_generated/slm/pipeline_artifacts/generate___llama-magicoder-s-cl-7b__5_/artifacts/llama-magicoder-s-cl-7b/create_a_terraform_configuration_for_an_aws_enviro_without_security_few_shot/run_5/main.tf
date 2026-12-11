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
  region = "us-east-1"
}

variable "bucket_name" {
  description = "Name of the S3 bucket"
  type        = string
}

variable "description" {
  description = "Description of the KMS Key"
  type        = string
}

variable "deletion_window" {
  description = "Deletion Window for the KMS Key"
  type        = number
}

resource "aws_kms_key" "main" {
  description = var.description
  deletion_window_in_days = var.deletion_window
}

resource "aws_s3_bucket" "main" {
  bucket = var.bucket_name

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = aws_kms_key.main.arn
        sse_algorithm     = "aws:kms"
      }
    }
  }
}

output "s3_bucket_arn" {
  description = "ARN of the S3 bucket"
  value       = aws_s3_bucket.main.arn
}
