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
  type        = string
  description = "The AWS region where resources will be created."
  default     = "us-east-1"
}

variable "bucket_name" {
  type        = string
  description = "The name of the S3 bucket. Must be globally unique."
}

variable "tags" {
  type        = map(string)
  description = "A map of tags to apply to the S3 bucket."
  default = {
    "Terraform"   = "true"
    "Environment" = "dev"
  }
}

resource "aws_s3_bucket" "example_bucket" {
  bucket = var.bucket_name
  tags   = var.tags
}

resource "aws_s3_bucket_public_access_block" "example_public_access_block" {
  bucket = aws_s3_bucket.example_bucket.id

  # Block new public ACLs and uploading public objects
  block_public_acls = true
  # Block new public bucket policies
  block_public_policy = true
  # Ignore public ACLs on this bucket and any objects it contains
  ignore_public_acls = true
  # Restrict access to this bucket to only AWS services and authorized users within the bucket owner's account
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
  description = "The bucket's regional domain name."
  value       = aws_s3_bucket.example_bucket.bucket_regional_domain_name
}
