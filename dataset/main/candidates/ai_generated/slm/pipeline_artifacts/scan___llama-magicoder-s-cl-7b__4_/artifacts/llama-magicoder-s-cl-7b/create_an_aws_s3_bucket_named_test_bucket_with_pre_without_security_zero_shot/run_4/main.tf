terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }

  required_version = ">= 1.5.0"
}

provider "aws" {
  region = "us-west-2"
}

variable "bucket_name" {
  type        = string
  description = "Name for the S3 bucket."
  default     = "test-bucket"
}

resource "aws_s3_bucket" "example" {
  bucket = var.bucket_name
  acl           = "private"
  force_destroy = false
  versioning {
    enabled = true
  }
  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }
  public_access_block {
    block_public_acls = true
    ignore_public_acls = true
    block_public_policy = true
    restrict_public_buckets = true
  }
}

output "bucket_name" {
  value = aws_s3_bucket.example.bucket
}
