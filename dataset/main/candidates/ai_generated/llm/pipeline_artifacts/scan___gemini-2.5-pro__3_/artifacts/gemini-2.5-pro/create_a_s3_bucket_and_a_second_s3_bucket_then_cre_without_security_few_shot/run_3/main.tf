terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.5"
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

variable "log_file_prefix" {
  description = "Prefix for the S3 server access log objects."
  type        = string
  default     = "log/"
}

# Use random_pet to ensure bucket names are unique
resource "random_pet" "bucket_suffix" {
  length = 2
}

# The primary S3 bucket for which logging will be enabled
resource "aws_s3_bucket" "primary" {
  bucket = "primary-bucket-${random_pet.bucket_suffix.id}"

  tags = {
    Name        = "Primary Bucket"
    Environment = "Example"
  }
}

# The target S3 bucket where logs will be stored
resource "aws_s3_bucket" "logging" {
  bucket = "logging-bucket-${random_pet.bucket_suffix.id}"

  tags = {
    Name        = "Logging Bucket"
    Environment = "Example"
  }
}

# S3 logging requires the target bucket to have specific ownership controls
resource "aws_s3_bucket_ownership_controls" "logging" {
  bucket = aws_s3_bucket.logging.id
  rule {
    object_ownership = "BucketOwnerPreferred"
  }
}

# Grant the S3 log delivery group write access to the logging bucket
resource "aws_s3_bucket_acl" "logging" {
  depends_on = [aws_s3_bucket_ownership_controls.logging]

  bucket = aws_s3_bucket.logging.id
  acl    = "log-delivery-write"
}


# Enable server access logging for the primary bucket
resource "aws_s3_bucket_logging" "primary" {
  bucket = aws_s3_bucket.primary.id

  target_bucket = aws_s3_bucket.logging.id
  target_prefix = var.log_file_prefix
}

output "primary_bucket_name" {
  description = "Name of the primary S3 bucket."
  value       = aws_s3_bucket.primary.bucket
}

output "logging_bucket_name" {
  description = "Name of the S3 bucket used for storing server access logs."
  value       = aws_s3_bucket.logging.bucket
}
