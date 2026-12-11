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
  region = "us-west-2"
}

variable "bucket_name" {
  description = "The name of the first S3 bucket"
  type        = string
}

variable "log_bucket_name" {
  description = "The name of the second S3 bucket for logging"
  type        = string
}

resource "aws_s3_bucket" "primary_bucket" {
  bucket = var.bucket_name
  acl    = "private"
}

resource "aws_s3_bucket" "log_bucket" {
  bucket = var.log_bucket_name
  acl    = "log-delivery-write"
}

resource "aws_s3_bucket_logging" "primary_bucket_logging" {
  bucket = aws_s3_bucket.primary_bucket.id

  logging_enabled {
    target_bucket = aws_s3_bucket.log_bucket.id
    target_prefix = "log/"
  }
}

output "primary_bucket_name" {
  description = "The name of the primary S3 bucket"
  value       = aws_s3_bucket.primary_bucket.id
}

output "log_bucket_name" {
  description = "The name of the log S3 bucket"
  value       = aws_s3_bucket.log_bucket.id
}
