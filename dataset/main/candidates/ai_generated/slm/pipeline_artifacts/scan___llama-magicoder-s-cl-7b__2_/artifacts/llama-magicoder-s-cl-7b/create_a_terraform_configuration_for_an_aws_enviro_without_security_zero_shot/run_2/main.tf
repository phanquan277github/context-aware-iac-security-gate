# Sample Terraform configuration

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

variable "description" {
  description = "Description of the KMS key."
  type        = string
}

variable "name" {
  description = "Name of the S3 bucket."
  type        = string
}

resource "aws_kms_key" "my_key" {
  description = var.description
  deletion_window_in_days = 30
}

resource "aws_s3_bucket" "my_bucket" {
  bucket = var.name

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = aws_kms_key.my_key.arn
        sse_algorithm     = "aws:kms"
      }
    }
  }
}
<|im_end|>

This Terraform code creates an AWS KMS key and an S3 bucket. It also uses the KMS key to encrypt the S3 bucket.
