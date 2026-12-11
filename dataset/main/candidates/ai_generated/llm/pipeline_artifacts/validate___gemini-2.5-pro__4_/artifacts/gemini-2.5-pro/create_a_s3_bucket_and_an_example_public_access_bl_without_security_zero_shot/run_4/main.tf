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
  description = "The AWS region where the resources will be created."
  default     = "us-east-1"
}

variable "bucket_name" {
  type        = string
  description = "The globally unique name for the S3 bucket."
}

variable "tags" {
  type        = map(string)
  description = "A map of tags to apply to the S3 bucket."
  default     = {}
}

locals {
  common_tags = merge(
    {
      "ManagedBy" = "Terraform"
    },
    var.tags
  )
}

resource "aws_s3_bucket" "main" {
  bucket = var.bucket_name
  tags   = local.common_tags
}

resource "aws_s3_bucket_public_access_block" "main" {
  bucket = aws_s3_bucket.main.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

output "s3_bucket_id" {
  description = "The name/ID of the S3 bucket."
  value       = aws_s3_bucket.main.id
}

output "s3_bucket_arn" {
  description = "The ARN of the S3 bucket."
  value       = aws_s3_bucket.main.arn
}

output "s3_bucket_domain_name" {
  description = "The bucket domain name. Will be of form bucketname.s3.amazonaws.com."
  value       = aws_s3_bucket.main.bucket_domain_name
}

output "s3_bucket_regional_domain_name" {
  description = "The bucket region-specific domain name."
  value       = aws_s3_bucket.main.bucket_regional_domain_name
}
