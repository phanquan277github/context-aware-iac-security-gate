# Required Providers
provider "aws" {
  version = "~> 5.0"
}

# Terraform Version
terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

# AWS Provider
provider "aws" {
  region = "us-west-2"
}

# Variables
variable "bucket_name" {
  description = "The name of the S3 bucket"
  type         = string
  default      = "my-s3-bucket"
}

# Resource: S3 Bucket
resource "aws_s3_bucket" "example" {
  bucket = var.bucket_name
}

# Resource: Public Access Block
resource "aws_s3_bucket_public_access_block" "example" {
  bucket = aws_s3_bucket.example.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Outputs
output "bucket_id" {
  value       = aws_s3_bucket.example.id
  description = "The name of the bucket"
}

output "public_access_block" {
  value       = aws_s3_bucket_public_access_block.example
  description = "The S3 Public Access Block configuration"
}
