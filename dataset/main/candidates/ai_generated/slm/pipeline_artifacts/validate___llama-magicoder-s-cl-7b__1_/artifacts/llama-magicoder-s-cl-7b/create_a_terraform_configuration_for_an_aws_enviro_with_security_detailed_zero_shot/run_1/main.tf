terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 3.0"
    }
  }
  required_version = "~> 1.0"
}

provider "aws" {
  region = "us-west-2"
}

resource "aws_kms_key" "example" {
  description             = "KMS key for S3 Bucket"
  deletion_window_in_days = 30
}

resource "aws_s3_bucket" "example" {
  bucket = "my-bucket"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "aws:kms"
        kms_key_id    = aws_kms_key.example.arn
      }
    }
  }
}
<|im_end|>
