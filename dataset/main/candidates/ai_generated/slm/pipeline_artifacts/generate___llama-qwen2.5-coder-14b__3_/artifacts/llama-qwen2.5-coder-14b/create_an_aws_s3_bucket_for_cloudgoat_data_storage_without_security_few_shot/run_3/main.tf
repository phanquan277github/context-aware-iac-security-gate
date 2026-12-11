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

variable "bucket_suffix" {
  description = "Suffix for the bucket names"
  type        = string
  default     = "test"
}

variable "web_bucket_name" {
  description = "Name of the web data S3 bucket"
  type        = string
  default     = "web-data-bucket-${var.bucket_suffix}"
}

resource "aws_s3_bucket" "cloudgoat_data" {
  bucket = "cloudgoat-data-bucket-${var.bucket_suffix}"

  acl = "private"

  versioning {
    enabled = true
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  tags = {
    Name = "cloudgoat-data-bucket-${var.bucket_suffix}"
  }
}

resource "aws_s3_bucket" "web_data" {
  bucket = var.web_bucket_name

  acl = "private"

  versioning {
    enabled = true
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  object_ownership = "BucketOwnerEnforced"

  public_access_block {
    block_public_acls       = true
    ignore_public_acls      = true
    block_public_policy     = true
    restrict_public_buckets = true
  }

  tags = {
    Name = var.web_bucket_name
  }
}

resource "aws_s3_object" "order_data2_csv" {
  bucket = aws_s3_bucket.web_data.bucket
  key    = "order_data2.csv"
  source = "path/to/local/file/order_data2.csv"

  acl = "public-read"
}

resource "aws_s3_bucket_policy" "web_data_policy" {
  bucket = aws_s3_bucket.web_data.bucket

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid = "AddPerm"
        Effect = "Allow"
        Principal = "*"
        Action = "s3:PutObject"
        Resource = "${aws_s3_bucket.web_data.arn}/*"
      }
    ]
  })
}

output "cloudgoat_bucket_arn" {
  description = "ARN of the CloudGoat data S3 bucket"
  value       = aws_s3_bucket.cloudgoat_data.arn
}

output "web_bucket_arn" {
  description = "ARN of the web data S3 bucket"
  value       = aws_s3_bucket.web_data.arn
}
