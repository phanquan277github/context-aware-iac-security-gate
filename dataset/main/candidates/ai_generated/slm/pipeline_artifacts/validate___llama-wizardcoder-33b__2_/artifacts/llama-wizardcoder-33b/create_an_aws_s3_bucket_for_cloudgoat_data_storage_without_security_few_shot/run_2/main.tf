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
  description = "Bucket name suffix"
  type        = string
  default     = "test"
}

resource "aws_s3_bucket" "cloud_goat_data_storage" {
  bucket = "cloud-goat-data-storage-${var.bucket_suffix}"

  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  versioning {
    enabled = true
  }

  ownership_controls {
    rule {
      object_ownership = "BucketOwnerEnforced"
    }
  }

  tags = {
    Name = "cloud-goat-data-storage-${var.bucket_suffix}"
  }
}

resource "aws_s3_bucket" "web_data_storage" {
  bucket = "web-data-storage-${var.bucket_suffix}"

  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  versioning {
    enabled = true
  }

  ownership_controls {
    rule {
      object_ownership = "BucketOwnerEnforced"
    }
  }

  tags = {
    Name = "web-data-storage-${var.bucket_suffix}"
  }
}

resource "aws_s3_bucket_public_access_block" "web_data_storage" {
  bucket = aws_s3_bucket.web_data_storage.id

  block_public_acls       = true
  block_public_policy    = true
  ignore_public_acls     = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_policy" "web_data_storage" {
  bucket = aws_s3_bucket.web_data_storage.id

  policy = <<POLICY
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "AllowPutObject",
      "Effect": "Allow",
      "Principal": "*",
      "Action": "s3:PutObject",
      "Resource": "arn:aws:s3:::${aws_s3_bucket.web_data_storage.id}/*"
    }
  ]
}
POLICY
}

resource "aws_s3_object" "order_data" {
  bucket  = aws_s3_bucket.web_data_storage.id
  key     = "order_data2.csv"
  source  = "./order_data2.csv"
}
