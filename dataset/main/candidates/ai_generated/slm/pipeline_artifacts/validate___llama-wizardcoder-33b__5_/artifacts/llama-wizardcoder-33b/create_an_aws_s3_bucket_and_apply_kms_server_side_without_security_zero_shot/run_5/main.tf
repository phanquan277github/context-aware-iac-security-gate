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
  region = "us-west-2"
}

resource "aws_kms_key" "terraform_kms_key" {
  description             = "KMS key for S3 Server Side Encryption"
  deletion_window_in_days = 7
}

resource "aws_s3_bucket" "terraform_s3_bucket" {
  bucket = "terraform-s3-bucket"
  acl    = "private"
  versioning {
    enabled = true
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = aws_kms_key.terraform_kms_key.arn
        sse_algorithm     = "aws:kms"
      }
    }
  }
}

output "s3_bucket_arn" {
  value = aws_s3_bucket.terraform_s3_bucket.arn
}

output "kms_key_arn" {
  value = aws_kms_key.terraform_kms_key.arn
}
