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

variable "bucket_suffix" {
  type        = string
  description = "Suffix to append to the bucket name"
  default     = "test"
}

locals {
  cloudgoat_bucket_name = "cloudgoat-${var.bucket_suffix}"
  web_data_bucket_name   = "web-data-${var.bucket_suffix}"
}

resource "aws_s3_bucket" "cloudgoat_bucket" {
  bucket = local.cloudgoat_bucket_name
  acl    = "private"

  ownership_controls {
    rule {
      object_ownership = "ObjectWriter"
    }
  }
}

resource "aws_s3_bucket" "web_data_bucket" {
  bucket = local.web_data_bucket_name
  acl    = "private"

  public_access_block {
    ignore_public_acls       = true
    block_public_acls        = true
    block_public_policy      = true
    restrict_public_buckets = true
  }

  versioning {
    enabled = true
  }
}

resource "aws_s3_object" "order_data" {
  bucket = aws_s3_bucket.web_data_bucket.bucket
  key    = "order_data2.csv"
  source = "./path/to/order_data2.csv"
}

resource "aws_s3_bucket_policy" "web_data_bucket_policy" {
  bucket = aws_s3_bucket.web_data_bucket.bucket
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = "s3:PutObject"
        Resource = "arn:aws:s3:::${aws_s3_bucket.web_data_bucket.bucket}/*"
        Principal = "*"
      }
    ]
  })
}

output "cloudgoat_bucket_name" {
  description = "Name of the CloudGoat S3 bucket"
  value       = aws_s3_bucket.cloudgoat_bucket.bucket
}

output "web_data_bucket_name" {
  description = "Name of the Web Data S3 bucket"
  value       = aws_s3_bucket.web_data_bucket.bucket
}
