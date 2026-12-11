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

variable "name_prefix" {
  description = "Prefix used for bucket naming"
  type        = string
  default     = "example-s3-logging"
}

resource "random_id" "suffix" {
  byte_length = 4
}

locals {
  source_bucket_name = "${var.name_prefix}-source-${random_id.suffix.hex}"
  target_bucket_name = "${var.name_prefix}-logs-${random_id.suffix.hex}"

  common_tags = {
    ManagedBy = "Terraform"
    Project   = "s3-logging-example"
  }
}

resource "aws_s3_bucket" "source" {
  bucket = local.source_bucket_name

  tags = merge(local.common_tags, {
    Name = local.source_bucket_name
    Role = "source"
  })
}

resource "aws_s3_bucket" "logs" {
  bucket = local.target_bucket_name

  tags = merge(local.common_tags, {
    Name = local.target_bucket_name
    Role = "log-target"
  })
}

resource "aws_s3_bucket_acl" "logs" {
  bucket = aws_s3_bucket.logs.id
  acl    = "log-delivery-write"
}

resource "aws_s3_bucket_logging" "source" {
  bucket        = aws_s3_bucket.source.id
  target_bucket = aws_s3_bucket.logs.id
  target_prefix = "log/"

  depends_on = [aws_s3_bucket_acl.logs]
}

output "source_bucket_name" {
  description = "Name of the source S3 bucket"
  value       = aws_s3_bucket.source.bucket
}

output "log_bucket_name" {
  description = "Name of the log target S3 bucket"
  value       = aws_s3_bucket.logs.bucket
}
