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
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "bucket_suffix" {
  description = "Suffix for bucket names"
  type        = string
  default     = "test"
}

variable "web_data_file_path" {
  description = "Local path to order_data2.csv"
  type        = string
  default     = "./order_data2.csv"
}

data "aws_caller_identity" "current" {}

data "aws_region" "current" {}

locals {
  cloudgoat_bucket_name = "cloudgoat-data-${var.bucket_suffix}-${data.aws_caller_identity.current.account_id}-${data.aws_region.current.name}"
  web_bucket_name       = "web-data-${var.bucket_suffix}-${data.aws_caller_identity.current.account_id}-${data.aws_region.current.name}"
}

resource "aws_s3_bucket" "cloudgoat_data" {
  bucket = local.cloudgoat_bucket_name

  tags = {
    Name        = local.cloudgoat_bucket_name
    Environment = "test"
  }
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
  bucket = local.web_bucket_name

  tags = {
    Name        = local.web_bucket_name
    Environment = "test"
  }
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
  restrict_public_buckets = true
  block_public_policy     = false
}

resource "aws_s3_object" "order_data2" {
  bucket = aws_s3_bucket.web_data.id
  key    = "order_data2.csv"
  source = var.web_data_file_path
  etag   = filemd5(var.web_data_file_path)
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
