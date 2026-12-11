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
  region = "us-west-2"
}

variable "kms_key_description" {
  type        = string
  description = "The description for the KMS key."
}

variable "kms_key_deletion_window_in_days" {
  type        = number
  description = "The deletion window in days for the KMS key."
}

variable "s3_bucket_name" {
  type        = string
  description = "The name for the S3 bucket."
}

resource "aws_kms_key" "my_key" {
  description             = var.kms_key_description
  deletion_window_in_days = var.kms_key_deletion_window_in_days
}

resource "aws_s3_bucket" "my_bucket" {
  bucket = var.s3_bucket_name

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = aws_kms_key.my_key.arn
        sse_algorithm     = "aws:kms"
      }
    }
  }
}

output "s3_bucket_id" {
  value = aws_s3_bucket.my_bucket.id
}

output "kms_key_arn" {
  value = aws_kms_key.my_key.arn
}
