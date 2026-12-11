terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">=5.0"
    }
  }
  required_version = ">=1.5.0"
}

provider "aws" {
  region = "us-west-2"
}

variable "bucket_name" {
  type        = string
  description = "The name of the S3 bucket"
}

variable "kms_key_id" {
  type        = string
  description = "The ID of the KMS key used for server side encryption"
}

resource "aws_s3_bucket" "example" {
  bucket = var.bucket_name

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = var.kms_key_id
        sse_algorithm     = "aws:kms"
      }
    }
  }
}

output "bucket_domain_name" {
  value       = aws_s3_bucket.example.bucket_domain_name
  description = "The bucket domain name"
}
