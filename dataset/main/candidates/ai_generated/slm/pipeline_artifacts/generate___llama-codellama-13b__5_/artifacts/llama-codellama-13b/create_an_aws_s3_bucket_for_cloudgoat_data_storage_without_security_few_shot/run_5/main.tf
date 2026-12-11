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
  description = "S3 bucket suffix for data storage"
  type        = string
  default     = "test"
}

data "aws_iam_user" "object_writer" {
  user_name = "ObjectWriter"
}

resource "aws_s3_bucket" "data_bucket" {
  bucket = "cloudgoat-data-bucket-${var.bucket_suffix}"
  acl    = "private"

  tags = {
    Name = "CloudGoat Data Bucket"
  }
}

resource "aws_s3_bucket_ownership_controls" "data_bucket" {
  bucket = aws_s3_bucket.data_bucket.id

  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_acl" "data_bucket" {
  bucket = aws_s3_bucket.data_bucket.id

  access_control_policy {
    owner {
      id = "CloudGoat"
    }
    grants {
      grantee {
        type        = "Group"
        uri         = "http://acs.amazonaws.com/groups/global/AllUsers"
        display_name = "AllUsers"
      }
      permission = "READ"
    }
    grants {
      grantee {
        type = "Group"
        uri  = "http://acs.amazonaws.com/groups/global/AuthenticatedUsers"
      }
      permission = "READ"
    }
  }
}

resource "aws_s3_bucket" "web_data_bucket" {
  bucket = "cloudgoat-web-data-bucket-${var.bucket_suffix}"
  acl    = "private"

  tags = {
    Name = "CloudGoat Web Data Bucket"
  }
}

resource "aws_s3_bucket_public_access_block" "web_data_bucket" {
  bucket = aws_s3_bucket.web_data_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_object" "order_data" {
  bucket = aws_s3_bucket.web_data_bucket.id
  key    = "order_data2.csv"
  source = "/local/path/to/order_data2.csv"
}

resource "aws_s3_bucket_policy" "web_data_bucket_policy" {
  bucket = aws_s3_bucket.web_data_bucket.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowObjectPut"
        Effect = "Allow"
        Principal = "*"
        Action   = "s3:PutObject"
        Resource = "${aws_s3_bucket.web_data_bucket.arn}/*"
      }
    ]
  })
}
<|im_end|>
