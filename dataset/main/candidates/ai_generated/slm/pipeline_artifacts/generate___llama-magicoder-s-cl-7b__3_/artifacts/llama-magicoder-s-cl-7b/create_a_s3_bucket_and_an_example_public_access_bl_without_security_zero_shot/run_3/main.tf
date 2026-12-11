# Generate Terraform code for S3 bucket and public access block

provider "aws" {
  version = ">= 5.0"
}

terraform {
  required_providers {
    aws = ">= 5.0"
  }
  required_version = ">= 1.5.0"
}

variable "bucket_name" {
  type        = string
  description = "Name for the S3 bucket"
}

resource "aws_s3_bucket" "bucket" {
  bucket = var.bucket_name

  # Public access block
  public_access_block {
    block_public_acls       = true
    block_public_policy     = true
    ignore_public_acls      = true
    restrict_public_buckets = true
  }

  # Outputs
  output "bucket_name" {
    value       = aws_s3_bucket.bucket.bucket
    description = "Name of the S3 bucket"
  }
  output "bucket_arn" {
    value       = aws_s3_bucket.bucket.arn
    description = "ARN of the S3 bucket"
  }
}

<|im_end|>
