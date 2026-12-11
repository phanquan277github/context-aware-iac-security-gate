provider "aws" {
  version = ">= 5.0"
  region  = "us-west-2"
}

variable "kms_key_description" {
  description = "Description for the KMS key"
  type        = string
  default     = "My KMS key"
}

variable "kms_key_deletion_window_in_days" {
  description = "Deletion window for KMS key"
  type        = number
  default     = 7
}

variable "s3_bucket_name" {
  description = "Name for the S3 bucket"
  type        = string
  default     = "my-s3-bucket"
}

resource "aws_kms_key" "this" {
  description             = var.kms_key_description
  deletion_window_in_days = var.kms_key_deletion_window_in_days
}

resource "aws_s3_bucket" "this" {
  bucket = var.s3_bucket_name
  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = aws_kms_key.this.arn
        sse_algorithm     = "aws:kms"
      }
    }
  }
}
