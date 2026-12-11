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
  region = "us-west-2"  # Change to your desired region
}

variable "bucket_name" {
  type        = string
  description = "The name of the S3 bucket"
  default     = "test-bucket"
}

variable "acl" {
  type        = string
  description = "The ACL of the S3 bucket"
  default     = "private"
}

variable "server_side_encryption_configuration" {
  type        = list(any)
  description = "The server-side encryption configuration of the S3 bucket"
  default     = [
    {
      rule = {
        apply_server_side_encryption_by_default = {
          sse_algorithm = "AES256"
        }
      }
    }
  ]
}

resource "aws_s3_bucket" "test_bucket" {
  bucket     = var.bucket_name
  acl        = var.acl
  force_destroy = false  # Prevents accidental destruction

  server_side_encryption_configuration = var.server_side_encryption_configuration

  versioning {
    enabled = true
  }

  public_access_block {
    block_public_acls       = true
    block_public_policy     = true
    ignore_public_acls      = true
    restrict_public_buckets = true
  }
}

output "bucket_arn" {
  description = "The ARN of the S3 bucket"
  value       = aws_s3_bucket.test_bucket.arn
}

output "bucket_name" {
  description = "The name of the S3 bucket"
  value       = aws_s3_bucket.test_bucket.bucket
}
