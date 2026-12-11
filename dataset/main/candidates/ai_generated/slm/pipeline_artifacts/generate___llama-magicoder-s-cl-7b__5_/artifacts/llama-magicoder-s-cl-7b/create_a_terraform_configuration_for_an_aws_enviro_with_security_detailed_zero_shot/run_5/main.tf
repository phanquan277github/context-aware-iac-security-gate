In the configuration above, you must replace `bucket_name` with your S3 bucket name, `kms_key_description` with your KMS key's description, and `kms_key_deletion_window_in_days` with the number of days after which the KMS key will be deleted.

terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 3.64"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

resource "aws_kms_key" "s3_bucket_kms_key" {
  description             = "S3 bucket encryption key"
  deletion_window_in_days = 30
}

resource "aws_s3_bucket" "my_bucket" {
  bucket = "bucket_name"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = aws_kms_key.s3_bucket_kms_key.arn
        sse_algorithm     = "aws:kms"
      }
    }
  }
}
<|im_end|>

This Terraform code creates an AWS KMS key, sets up an S3 bucket with server-side encryption, and references the KMS key in the bucket's server-side encryption configuration.
