terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.5"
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

variable "bucket_name_prefix" {
  description = "Prefix for the S3 bucket name. A random suffix will be added to ensure uniqueness."
  type        = string
  default     = "mybucket"
}

variable "object_lock_retention_days" {
  description = "Default retention period in days for objects in the bucket"
  type        = number
  default     = 30
}

# Resource to generate a random name component to ensure bucket name uniqueness
resource "random_pet" "suffix" {
  length = 2
}

# S3 bucket with Object Lock enabled at creation time
resource "aws_s3_bucket" "main" {
  bucket               = "${var.bucket_name_prefix}-${random_pet.suffix.id}"
  object_lock_enabled = true

  tags = {
    Name        = "${var.bucket_name_prefix}-object-lock-bucket"
    Environment = "demo"
  }
}

# Object Lock configuration for the S3 bucket
resource "aws_s3_bucket_object_lock_configuration" "main" {
  bucket = aws_s3_bucket.main.id

  rule {
    default_retention {
      mode = "COMPLIANCE"
      days = var.object_lock_retention_days
    }
  }
}

output "bucket_name" {
  description = "The globally unique name of the S3 bucket"
  value       = aws_s3_bucket.main.bucket
}

output "bucket_arn" {
  description = "The ARN of the S3 bucket"
  value       = aws_s3_bucket.main.arn
}

output "object_lock_mode" {
  description = "The default Object Lock retention mode for the bucket"
  value       = aws_s3_bucket_object_lock_configuration.main.rule.default_retention.mode
}

output "object_lock_retention_days" {
  description = "The default Object Lock retention period in days"
  value       = aws_s3_bucket_object_lock_configuration.main.rule.default_retention.days
}
