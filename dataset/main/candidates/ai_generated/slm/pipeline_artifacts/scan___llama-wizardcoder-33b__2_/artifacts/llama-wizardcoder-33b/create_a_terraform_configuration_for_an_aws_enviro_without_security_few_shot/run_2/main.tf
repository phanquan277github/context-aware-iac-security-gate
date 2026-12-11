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

variable "kms_key_description" {
  description = "Description of the KMS key"
  type        = string
}

variable "kms_key_deletion_window_in_days" {
  description = "Deletion window of the KMS key"
  type        = number
}

variable "bucket_name" {
  description = "Name of the S3 bucket"
  type        = string
}

variable "sse_algorithm" {
  description = "Server-side encryption algorithm"
  type        = string
  default     = "aws:kms"
}

resource "aws_kms_key" "main" {
  description             = var.kms_key_description
  deletion_window_in_days = var.kms_key_deletion_window_in_days
}

resource "aws_s3_bucket" "main" {
  bucket = var.bucket_name

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = aws_kms_key.main.arn
        sse_algorithm      = var.sse_algorithm
      }
    }
  }
}
