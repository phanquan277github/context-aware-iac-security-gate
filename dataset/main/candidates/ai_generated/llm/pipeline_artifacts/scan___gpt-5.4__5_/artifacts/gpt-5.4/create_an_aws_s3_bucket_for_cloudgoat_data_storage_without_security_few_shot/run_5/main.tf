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
  description = "Suffix used to create unique S3 bucket names"
  type        = string
  default     = "test"
}

variable "order_data_file_path" {
  description = "Local file path for order_data2.csv"
  type        = string
  default     = "./order_data2.csv"
}

locals {
  cloudgoat_bucket_name = "cloudgoat-data-${var.bucket_suffix}"
  web_data_bucket_name  = "cloudgoat-web-data-${var.bucket_suffix}"

  common_tags = {
    Project = "CloudGoat"
  }
}

resource "aws_s3_bucket" "cloudgoat_data" {
  bucket = local.cloudgoat_bucket_name

  tags = merge(local.common_tags, {
    Name = local.cloudgoat_bucket_name
  })
}

resource "aws_s3_bucket_ownership_controls" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id

  rule {
    object_ownership = "ObjectWriter"
  }
}

resource "aws_s3_bucket_acl" "cloudgoat_data" {
  depends_on = [aws_s3_bucket_ownership_controls.cloudgoat_data]

  bucket = aws_s3_bucket.cloudgoat_data.id
  acl    = "private"
}

resource "aws_s3_bucket" "web_data" {
  bucket = local.web_data_bucket_name

  tags = merge(local.common_tags, {
    Name = local.web_data_bucket_name
  })
}

resource "aws_s3_bucket_ownership_controls" "web_data" {
  bucket = aws_s3_bucket.web_data.id

  rule {
    object_ownership = "ObjectWriter"
  }
}

resource "aws_s3_bucket_acl" "web_data" {
  depends_on = [aws_s3_bucket_ownership_controls.web_data]

  bucket = aws_s3_bucket.web_data.id
  acl    = "private"
}

resource "aws_s3_bucket_public_access_block" "web_data" {
  bucket = aws_s3_bucket.web_data.id

  block_public_acls       = true
  ignore_public_acls      = true
  block_public_policy     = false
  restrict_public_buckets = true
}

resource "aws_s3_object" "order_data2" {
  bucket       = aws_s3_bucket.web_data.id
  key          = "order_data2.csv"
  source       = var.order_data_file_path
  content_type = "text/csv"
  etag         = filemd5(var.order_data_file_path)

  tags = merge(local.common_tags, {
    Name = "order_data2.csv"
  })
}

data "aws_iam_policy_document" "web_data_put_object" {
  statement {
    sid    = "AllowPutObjectForAllPrincipals"
    effect = "Allow"

    principals {
      type        = "*"
      identifiers = ["*"]
    }

    actions = [
      "s3:PutObject"
    ]

    resources = [
      "${aws_s3_bucket.web_data.arn}/*"
    ]
  }
}

resource "aws_s3_bucket_policy" "web_data" {
  bucket = aws_s3_bucket.web_data.id
  policy = data.aws_iam_policy_document.web_data_put_object.json
}

output "cloudgoat_data_bucket_name" {
  description = "Name of the CloudGoat data bucket"
  value       = aws_s3_bucket.cloudgoat_data.bucket
}

output "web_data_bucket_name" {
  description = "Name of the web data bucket"
  value       = aws_s3_bucket.web_data.bucket
}

output "uploaded_object_key" {
  description = "Uploaded object key in the web data bucket"
  value       = aws_s3_object.order_data2.key
}
