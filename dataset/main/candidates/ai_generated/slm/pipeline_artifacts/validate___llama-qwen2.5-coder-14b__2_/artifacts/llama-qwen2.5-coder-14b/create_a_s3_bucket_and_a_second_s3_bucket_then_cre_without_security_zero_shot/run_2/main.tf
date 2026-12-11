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

variable "bucket_name_1" {
  description = "The name of the first S3 bucket"
  type        = string
}

variable "bucket_name_2" {
  description = "The name of the second S3 bucket"
  type        = string
}

resource "aws_s3_bucket" "primary_bucket" {
  bucket = var.bucket_name_1
  acl    = "private"
}

resource "aws_s3_bucket" "logging_bucket" {
  bucket = var.bucket_name_2
  acl    = "log-delivery-write"
}

resource "aws_s3_bucket_logging" "logging_config" {
  bucket = aws_s3_bucket.primary_bucket.id

  target_bucket = aws_s3_bucket.logging_bucket.id
  target_prefix = "log/"
}

output "primary_bucket_name" {
  description = "The name of the primary S3 bucket"
  value       = aws_s3_bucket.primary_bucket.bucket
}

output "logging_bucket_name" {
  description = "The name of the logging S3 bucket"
  value       = aws_s3_bucket.logging_bucket.bucket
}
