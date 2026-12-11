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
  region = var.region
}

variable "region" {
  description = "The AWS region to deploy the S3 bucket"
  type        = string
  default     = "us-east-1"
}

variable "bucket_name" {
  description = "The name of the S3 bucket"
  type        = string
  default     = "mybucket"
}

resource "aws_s3_bucket" "my_bucket" {
  bucket        = var.bucket_name
  region        = var.region
  object_lock_enabled_for_bucket = true
}

resource "aws_s3_bucket_object_lock_configuration" "my_bucket_object_lock" {
  bucket = aws_s3_bucket.my_bucket.id

  rule {
    default_retention {
      mode = "COMPLIANCE"
      days = 30
    }
  }
}

output "bucket_name" {
  description = "The name of the created S3 bucket"
  value       = aws_s3_bucket.my_bucket.bucket
}

output "object_lock_enabled" {
  description = "Whether object lock is enabled for the bucket"
  value       = aws_s3_bucket.my_bucket.object_lock_enabled_for_bucket
}
