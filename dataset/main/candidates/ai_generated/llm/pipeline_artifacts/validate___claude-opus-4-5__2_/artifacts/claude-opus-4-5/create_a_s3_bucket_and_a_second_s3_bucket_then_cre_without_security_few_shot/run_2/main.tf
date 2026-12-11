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

variable "main_bucket_name" {
  description = "Name of the main S3 bucket"
  type        = string
  default     = "main-bucket"
}

variable "log_bucket_name" {
  description = "Name of the logging S3 bucket"
  type        = string
  default     = "log-bucket"
}

# Main S3 bucket
resource "aws_s3_bucket" "main" {
  bucket = var.main_bucket_name

  tags = {
    Name = var.main_bucket_name
  }
}

# Logging S3 bucket
resource "aws_s3_bucket" "logs" {
  bucket = var.log_bucket_name

  tags = {
    Name = var.log_bucket_name
  }
}

# Bucket ownership controls for log bucket (required for ACL)
resource "aws_s3_bucket_ownership_controls" "logs" {
  bucket = aws_s3_bucket.logs.id

  rule {
    object_ownership = "BucketOwnerPreferred"
  }
}

# ACL for log bucket to allow log delivery
resource "aws_s3_bucket_acl" "logs" {
  depends_on = [aws_s3_bucket_ownership_controls.logs]

  bucket = aws_s3_bucket.logs.id
  acl    = "log-delivery-write"
}

# Logging configuration for main bucket
resource "aws_s3_bucket_logging" "main" {
  bucket = aws_s3_bucket.main.id

  target_bucket = aws_s3_bucket.logs.id
  target_prefix = "log/"
}

output "main_bucket_arn" {
  description = "ARN of the main S3 bucket"
  value       = aws_s3_bucket.main.arn
}

output "log_bucket_arn" {
  description = "ARN of the logging S3 bucket"
  value       = aws_s3_bucket.logs.arn
}
