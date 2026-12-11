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
  region = "your-region"
}

variable "bucket_name" {
  type        = string
  description = "The name of the S3 bucket to create."
  default     = "mybucket"
}

resource "aws_s3_bucket" "mybucket" {
  bucket = var.bucket_name
  object_lock_configuration {
    object_lock_enabled = true
  }
}

output "bucket_name" {
  description = "The name of the bucket."
  value        = aws_s3_bucket.mybucket.bucket
}
