terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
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
  type        = string
  description = "The AWS region to deploy resources in."
  default     = "us-east-1"
}

variable "bucket_name_prefix" {
  type        = string
  description = "The prefix for the S3 bucket name. A random suffix will be appended."
  default     = "example-tf-bucket"
}

resource "random_string" "bucket_suffix" {
  length  = 8
  special = false
  upper   = false
}

locals {
  bucket_name = "${var.bucket_name_prefix}-${random_string.bucket_suffix.result}"
}

resource "aws_s3_bucket" "example_bucket" {
  bucket = local.bucket_name

  tags = {
    Name        = local.bucket_name
    Environment = "Example"
    ManagedBy   = "Terraform"
  }
}

resource "aws_s3_bucket_public_access_block" "example_bucket_public_access_block" {
  bucket = aws_s3_bucket.example_bucket.id

  # Block new public ACLs and uploading public objects
  block_public_acls = true

  # Block new public bucket policies
  block_public_policy = true

  # Retroactively remove public access granted through public ACLs
  ignore_public_acls = true

  # Block new and retroactively remove public access granted through public bucket policies
  restrict_public_buckets = true
}

output "s3_bucket_id" {
  description = "The ID (name) of the S3 bucket."
  value       = aws_s3_bucket.example_bucket.id
}

output "s3_bucket_arn" {
  description = "The ARN of the S3 bucket."
  value       = aws_s3_bucket.example_bucket.arn
}

output "s3_bucket_regional_domain_name" {
  description = "The regional domain name of the S3 bucket."
  value       = aws_s3_bucket.example_bucket.bucket_regional_domain_name
}
