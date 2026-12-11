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

variable "source_bucket_name" {
  description = "Name of the source S3 bucket"
  type        = string
  default     = "my-source-bucket"
}

variable "logging_bucket_name" {
  description = "Name of the logging S3 bucket"
  type        = string
  default     = "my-logging-bucket"
}

# Logging bucket to store access logs
resource "aws_s3_bucket" "logging" {
  bucket = var.logging_bucket_name

  tags = {
    Name    = var.logging_bucket_name
    Purpose = "access-logging"
  }
}

# Source bucket that will have logging enabled
resource "aws_s3_bucket" "source" {
  bucket = var.source_bucket_name

  tags = {
    Name = var.source_bucket_name
  }
}

# Grant S3 logging service permission to write to the logging bucket
resource "aws_s3_bucket_ownership_controls" "logging" {
  bucket = aws_s3_bucket.logging.id

  rule {
    object_ownership = "BucketOwnerPreferred"
  }
}

resource "aws_s3_bucket_acl" "logging" {
  depends_on = [aws_s3_bucket_ownership_controls.logging]

  bucket = aws_s3_bucket.logging.id
  acl    = "log-delivery-write"
}

# Configure logging for the source bucket
resource "aws_s3_bucket_logging" "source" {
  bucket = aws_s3_bucket.source.id

  target_bucket = aws_s3_bucket.logging.id
  target_prefix = "log/"
}

output "source_bucket_arn" {
  description = "ARN of the source S3 bucket"
  value       = aws_s3_bucket.source.arn
}

output "logging_bucket_arn" {
  description = "ARN of the logging S3 bucket"
  value       = aws_s3_bucket.logging.arn
}
