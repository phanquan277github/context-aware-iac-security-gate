terraform {
  required_version = ">=1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">=5.0"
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

resource "aws_s3_bucket" "cloudgoat_data" {
  bucket = "cloudgoat-data-${var.bucket_suffix}"

  tags = {
    Name = "cloudgoat-data-${var.bucket_suffix}"
  }

  acl    = "private"
  object_ownership_controls {
    object_ownership = "ObjectWriter"
  }
}

resource "aws_s3_bucket" "web_data" {
  bucket = "web-data-${var.bucket_suffix}"

  tags = {
    Name = "web-data-${var.bucket_suffix}"
  }

  acl    = "private"
  object_ownership_controls {
    object_ownership = "ObjectWriter"
  }

  versioning {
    enabled = true
  }

  public_access_block {
    ignore_public_acls = true
    block_public_acls  = true
    block_public_policy = true
  }
}

resource "aws_s3_bucket_object" "data" {
  bucket = aws_s3_bucket.web_data.id
  key    = "order_data2.csv"
  source = "./order_data2.csv"
}

resource "aws_s3_bucket_policy" "web_data" {
  bucket = aws_s3_bucket.web_data.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowPutObject"
        Effect = "Allow"
        Principal = "*"
        Action   = "s3:PutObject"
        Resource = "${aws_s3_bucket.web_data.arn}/*"
      },
    ]
  })
}
