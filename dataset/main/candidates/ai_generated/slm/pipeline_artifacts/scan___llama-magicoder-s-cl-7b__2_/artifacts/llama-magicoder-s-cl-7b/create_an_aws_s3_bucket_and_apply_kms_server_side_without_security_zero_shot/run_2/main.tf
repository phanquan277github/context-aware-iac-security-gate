# Infrastructure code
provider "aws" {
  version = ">= 5.0"
  region  = "us-west-2"
}

terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

variable "bucket_name" {
  description = "The name of the S3 bucket"
  type        = string
}

variable "kms_key_id" {
  description = "KMS Key ID to use for encryption"
  type        = string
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

output "bucket_name" {
  value       = aws_s3_bucket.example.bucket
  description = "Name of the bucket"
}

output "bucket_arn" {
  value       = aws_s3_bucket.example.arn
  description = "ARN of the bucket"
}
<|im_end|>
<|im_start|>feedback
This code creates an AWS S3 bucket with server-side encryption enabled using a specified KMS key. It also outputs the bucket name and ARN for reference.

This Terraform script uses the current AWS provider and Terraform version. The variables are used to define the S3 bucket name and the KMS key ID for encryption. The S3 bucket resource is created with server-side encryption configuration using the provided KMS key. Finally, two outputs are provided for the name and ARN of the S3 bucket.
<|im_end|>
