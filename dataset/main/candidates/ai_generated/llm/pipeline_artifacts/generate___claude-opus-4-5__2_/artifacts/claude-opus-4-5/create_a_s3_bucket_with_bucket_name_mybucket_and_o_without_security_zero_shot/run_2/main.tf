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
  region = var.aws_region
}

variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
}

variable "bucket_name" {
  description = "Name of the S3 bucket"
  type        = string
  default     = "mybucket"
}

variable "object_lock_retention_days" {
  description = "Number of days for object lock retention"
  type        = number
  default     = 30
}

resource "aws_s3_bucket" "main" {
  bucket              = var.bucket_name
  object_lock_enabled = true

  tags = {
    Name = var.bucket_name
  }
}

resource "aws_s3_bucket_object_lock_configuration" "main" {
  bucket = aws_s3_bucket.main.id

  rule {
    default_retention {
      mode = "GOVERNANCE"
      days = var.object_lock_retention_days
    }
  }
}

output "bucket_id" {
  description = "The ID of the S3 bucket"
  value       = aws_s3_bucket.main.id
}

output "bucket_arn" {
  description = "The ARN of the S3 bucket"
  value       = aws_s3_bucket.main.arn
}

output "object_lock_configuration" {
  description = "The object lock configuration of the bucket"
  value       = aws_s3_bucket_object_lock_configuration.main.id
}
