terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
  required_version = ">= 1.5.0"
}

provider "aws" {
  region = "us-west-2"
}

variable "kms_key_description" {
  type        = string
  description = "A description for the KMS key"
}

variable "kms_key_deletion_window_in_days" {
  type        = number
  description = "The deletion window in days"
}

variable "bucket_name" {
  type        = string
  description = "The name of the S3 bucket"
}

resource "aws_kms_key" "main" {
  description               = var.kms_key_description
  deletion_window_in_days = var.kms_key_deletion_window_in_days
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
