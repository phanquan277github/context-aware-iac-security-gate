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
  description = "The AWS region to deploy resources in."
  type        = string
  default     = "us-east-1"
}

variable "bucket_name_prefix" {
  description = "Prefix for the S3 bucket name. A random suffix will be appended to ensure uniqueness."
  type        = string
  default     = "my-tf-example-bucket"
}

variable "tags" {
  description = "A map of tags to assign to the bucket."
  type        = map(string)
  default = {
    Terraform   = "true"
    Environment = "dev"
  }
}

resource "random_pet" "bucket_suffix" {
  length = 2
}

resource "aws_s3_bucket" "example_bucket" {
  bucket = "${var.bucket_name_prefix}-${random_pet.bucket_suffix.id}"

  tags = var.tags
}

resource "aws_s3_bucket_public_access_block" "example_public_access_block" {
  bucket = aws_s3_bucket.example_bucket.id

  # Blocks public access to the bucket and its objects through new or existing ACLs.
  block_public_acls = true

  # Blocks public access to the bucket and its objects through new or existing bucket policies.
  block_public_policy = true

  # Causes S3 to ignore public ACLs on this bucket and any objects that it contains.
  ignore_public_acls = true

  # Blocks public and cross-account access to the bucket and its objects if it has a public policy.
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
  description = "The bucket region-specific domain name."
  value       = aws_s3_bucket.example_bucket.bucket_regional_domain_name
}
