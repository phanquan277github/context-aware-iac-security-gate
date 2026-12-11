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
  region = "us-west-2" // replace with your region
}

variable "kms_description" {
  type        = string
  description = "The description of the KMS key."
}

variable "kms_deletion_window_in_days" {
  type        = number
  description = "The waiting period, in days, before AWS KMS can delete the KMS key."
}

variable "s3_bucket_name" {
  type        = string
  description = "The name of the S3 bucket."
}

resource "aws_kms_key" "kms_key" {
  description               = var.kms_description
  deletion_window_in_days = var.kms_deletion_window_in_days
}

resource "aws_s3_bucket" "s3_bucket" {
  bucket = var.s3_bucket_name

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = aws_kms_key.kms_key.arn
        sse_algorithm     = "aws:kms"
      }
    }
  }
}
