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
  region = "us-west-2"  # specify your region
}

variable "key_description" {
  type        = string
  description = "Description for the KMS key"
}

variable "key_deletion_window_in_days" {
  type        = number
  description = "Deletion window in days for the KMS key"
}

variable "bucket_name" {
  type        = string
  description = "Name for the S3 bucket"
}

resource "aws_kms_key" "my_key" {
  description               = var.key_description
  deletion_window_in_days  = var.key_deletion_window_in_days
  enable_key_rotation      = true
}

resource "aws_s3_bucket" "my_bucket" {
  bucket = var.bucket_name
  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = aws_kms_key.my_key.arn
        sse_algorithm     = "aws:kms"
      }
    }
  }
}

output "kms_key_arn" {
  value = aws_kms_key.my_key.arn
}

output "s3_bucket_name" {
  value = aws_s3_bucket.my_bucket.bucket
}
