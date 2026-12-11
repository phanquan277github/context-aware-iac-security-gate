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
  region = "us-east-1"  // specify your region here
}

variable "bucket_name" {
  type    = string
  default = "my-example-bucket"
}

variable "kms_description" {
  type    = string
  default = "KMS key for S3 bucket encryption"
}

variable "kms_deletion_window_in_days" {
  type    = number
  default = 10
}

resource "aws_kms_key" "s3_encryption" {
  description             = var.kms_description
  deletion_window_in_days = var.kms_deletion_window_in_days
}

resource "aws_s3_bucket" "example_bucket" {
  bucket = var.bucket_name
}

resource "aws_s3_bucket_server_side_encryption_configuration" "example_bucket" {
  bucket = aws_s3_bucket.example_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3_encryption.arn
      sse_algorithm     = "aws:kms"
    }
  }
}
