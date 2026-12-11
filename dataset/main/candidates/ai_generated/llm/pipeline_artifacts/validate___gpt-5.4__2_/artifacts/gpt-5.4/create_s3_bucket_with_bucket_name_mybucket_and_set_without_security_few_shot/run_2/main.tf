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

resource "aws_s3_bucket" "mybucket" {
  bucket = "mybucket"

  tags = {
    Name = "mybucket"
  }
}

resource "aws_s3_bucket_ownership_controls" "mybucket" {
  bucket = aws_s3_bucket.mybucket.id

  rule {
    object_ownership = "BucketOwnerPreferred"
  }
}

resource "aws_s3_bucket_acl" "mybucket_private" {
  depends_on = [aws_s3_bucket_ownership_controls.mybucket]
  bucket     = aws_s3_bucket.mybucket.id
  acl        = "private"
}

output "bucket_id" {
  description = "ID of the S3 bucket"
  value       = aws_s3_bucket.mybucket.id
}

output "bucket_arn" {
  description = "ARN of the S3 bucket"
  value       = aws_s3_bucket.mybucket.arn
}
