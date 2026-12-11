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

locals {
  kms_key_description = "KMS key for encrypting S3 bucket objects"
  s3_bucket_name      = "my-s3-bucket"
  deletion_window_in_days = 7
}

resource "aws_kms_key" "my_kms_key" {
  description = local.kms_key_description
  deletion_window_in_days = local.deletion_window_in_days
}

resource "aws_s3_bucket" "my_s3_bucket" {
  bucket = local.s3_bucket_name
}

resource "aws_s3_bucket_server_side_encryption_configuration" "my_s3_bucket_encryption" {
  bucket = aws_s3_bucket.my_s3_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.my_kms_key.arn
    }
  }
}
<|im_end|>
