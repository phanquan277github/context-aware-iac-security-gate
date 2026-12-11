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

variable "bucket_name" {
  description = "Base name for the S3 bucket"
  type        = string
  default     = "mybucket"
}

# S3 bucket names must be globally unique. A random suffix is added to ensure this.
resource "random_string" "suffix" {
  length  = 8
  special = false
  upper   = false
}

# Create the S3 bucket resource
resource "aws_s3_bucket" "main" {
  bucket = "${var.bucket_name}-${random_string.suffix.result}"

  tags = {
    Name      = "${var.bucket_name}-${random_string.suffix.result}"
    ManagedBy = "Terraform"
  }
}

# Configure S3 bucket ownership controls
resource "aws_s3_bucket_ownership_controls" "main" {
  bucket = aws_s3_bucket.main.id

  rule {
    object_ownership = "BucketOwnerPreferred"
  }
}

# Apply a private ACL to the bucket, ensuring it runs after ownership controls are set
resource "aws_s3_bucket_acl" "main" {
  depends_on = [aws_s3_bucket_ownership_controls.main]

  bucket = aws_s3_bucket.main.id
  acl    = "private"
}

output "bucket_id" {
  description = "The ID (name) of the S3 bucket."
  value       = aws_s3_bucket.main.id
}

output "bucket_arn" {
  description = "The ARN of the S3 bucket."
  value       = aws_s3_bucket.main.arn
}

output "bucket_regional_domain_name" {
  description = "The regional domain name of the S3 bucket."
  value       = aws_s3_bucket.main.bucket_regional_domain_name
}
