terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

variable "aws_region" {
  description = "AWS region for the resources"
  type        = string
  default     = "us-east-1"
}

variable "bucket_prefix" {
  description = "Prefix for the S3 bucket name to ensure uniqueness"
  type        = string
  default     = "my-secure-app-bucket"
}

# S3 bucket names must be globally unique. Using a random suffix helps ensure this.
resource "random_pet" "suffix" {
  length = 2
}

# Create an S3 bucket
resource "aws_s3_bucket" "main" {
  bucket = "${var.bucket_prefix}-${random_pet.suffix.id}"

  tags = {
    Name        = "${var.bucket_prefix}-${random_pet.suffix.id}"
    Environment = "Example"
  }
}

# Configure the Public Access Block for the S3 bucket.
# This is the recommended default for preventing accidental public exposure.
resource "aws_s3_bucket_public_access_block" "main" {
  bucket = aws_s3_bucket.main.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

output "bucket_id" {
  description = "The ID (name) of the S3 bucket"
  value       = aws_s3_bucket.main.id
}

output "bucket_arn" {
  description = "The ARN of the S3 bucket"
  value       = aws_s3_bucket.main.arn
}

output "bucket_regional_domain_name" {
  description = "The regional domain name of the S3 bucket"
  value       = aws_s3_bucket.main.bucket_regional_domain_name
}
