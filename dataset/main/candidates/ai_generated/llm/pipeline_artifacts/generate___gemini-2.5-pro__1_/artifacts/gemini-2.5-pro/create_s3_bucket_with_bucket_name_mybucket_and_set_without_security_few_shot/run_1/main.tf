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

# Create a unique S3 bucket name by appending a random suffix
resource "random_pet" "suffix" {
  length = 2
}

# Create the S3 bucket
resource "aws_s3_bucket" "main" {
  bucket = "${var.bucket_name}-${random_pet.suffix.id}"

  tags = {
    Name = "${var.bucket_name}-${random_pet.suffix.id}"
  }
}

# Configure S3 bucket ownership controls
resource "aws_s3_bucket_ownership_controls" "main" {
  bucket = aws_s3_bucket.main.id

  rule {
    object_ownership = "BucketOwnerPreferred"
  }
}

# Configure S3 bucket ACL to private, depending on ownership controls
resource "aws_s3_bucket_acl" "main" {
  depends_on = [aws_s3_bucket_ownership_controls.main]

  bucket = aws_s3_bucket.main.id
  acl    = "private"
}

output "bucket_id" {
  description = "The ID (name) of the S3 bucket"
  value       = aws_s3_bucket.main.id
}

output "bucket_arn" {
  description = "The ARN of the S3 bucket"
  value       = aws_s3_bucket.main.arn
}
