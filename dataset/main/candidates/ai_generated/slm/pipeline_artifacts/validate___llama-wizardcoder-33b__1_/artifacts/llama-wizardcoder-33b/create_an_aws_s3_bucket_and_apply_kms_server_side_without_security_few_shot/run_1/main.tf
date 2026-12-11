terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
      version = ">=4.50"
    }
  }

  required_version = ">= 1.5.0"
}

provider "aws" {
  region = "us-west-2"
}

resource "aws_kms_key" "example" {
  description = "KMS key for S3 server-side encryption"
  deletion_window_in_days = 7
}

resource "aws_s3_bucket" "example" {
  bucket = "my-encrypted-bucket"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = aws_kms_key.example.arn
        sse_algorithm     = "aws:kms"
      }
    }
  }

  versioning {
    enabled = true
  }
}
