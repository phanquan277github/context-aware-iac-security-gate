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

variable "bucket_prefix" {
  description = "Prefix for the S3 bucket name. A random suffix will be appended."
  type        = string
  default     = "mybucket"
}

# S3 bucket names must be globally unique. A random suffix helps ensure this.
resource "random_pet" "suffix" {
  length = 2
}

# Create an S3 bucket with Object Lock enabled.
resource "aws_s3_bucket" "main" {
  bucket = "${var.bucket_prefix}-${random_pet.suffix.id}"

  # This argument is required to enable Object Lock.
  object_lock_enabled = true

  tags = {
    Name        = "${var.bucket_prefix}-${random_pet.suffix.id}"
    Project     = "S3 Object Lock Example"
    ManagedBy   = "Terraform"
    Object-Lock = "Enabled"
  }
}

# Object Lock requires bucket versioning to be enabled.
resource "aws_s3_bucket_versioning" "main" {
  bucket = aws_s3_bucket.main.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Configure the Object Lock settings for the bucket.
resource "aws_s3_bucket_object_lock_configuration" "main" {
  bucket = aws_s3_bucket.main.id

  rule {
    default_retention {
      mode = "GOVERNANCE"
      days = 30
    }
  }

  # Ensure versioning is enabled before applying the object lock configuration.
  depends_on = [aws_s3_bucket_versioning.main]
}

output "bucket_name" {
  description = "The name of the S3 bucket with Object Lock enabled."
  value       = aws_s3_bucket.main.bucket
}

output "bucket_arn" {
  description = "The ARN of the S3 bucket."
  value       = aws_s3_bucket.main.arn
}
