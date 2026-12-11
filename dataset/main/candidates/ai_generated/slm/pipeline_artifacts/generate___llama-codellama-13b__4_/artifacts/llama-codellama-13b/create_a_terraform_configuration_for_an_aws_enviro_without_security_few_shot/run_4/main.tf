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
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
}

variable "kms_description" {
  description = "Description for the KMS key"
  type        = string
}

variable "kms_deletion_window_in_days" {
  description = "Deletion window for the KMS key"
  type        = number
  default     = 7
}

variable "bucket_name" {
  description = "Name of the S3 bucket"
  type        = string
}

resource "aws_kms_key" "main" {
  description              = var.kms_description
  deletion_window_in_days  = var.kms_deletion_window_in_days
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
