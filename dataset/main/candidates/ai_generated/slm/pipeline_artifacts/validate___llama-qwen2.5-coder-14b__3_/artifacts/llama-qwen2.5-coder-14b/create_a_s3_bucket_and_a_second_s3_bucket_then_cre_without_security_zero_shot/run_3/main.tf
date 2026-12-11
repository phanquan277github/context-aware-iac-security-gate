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
  region = var.region
}

variable "region" {
  description = "The AWS region to deploy resources"
  type        = string
  default     = "us-west-2"
}

variable "bucket_name" {
  description = "The name of the S3 bucket"
  type        = string
}

variable "log_bucket_name" {
  description = "The name of the S3 bucket to store logs"
  type        = string
}

resource "aws_s3_bucket" "main_bucket" {
  bucket = var.bucket_name
}

resource "aws_s3_bucket" "log_bucket" {
  bucket = var.log_bucket_name
}

resource "aws_s3_bucket_logging" "main_bucket_logging" {
  bucket = aws_s3_bucket.main_bucket.bucket

  target_bucket = aws_s3_bucket.log_bucket.bucket
  target_prefix = "log/"
}

output "main_bucket_name" {
  description = "The name of the main S3 bucket"
  value       = aws_s3_bucket.main_bucket.bucket
}

output "log_bucket_name" {
  description = "The name of the log S3 bucket"
  value       = aws_s3_bucket.log_bucket.bucket
}
