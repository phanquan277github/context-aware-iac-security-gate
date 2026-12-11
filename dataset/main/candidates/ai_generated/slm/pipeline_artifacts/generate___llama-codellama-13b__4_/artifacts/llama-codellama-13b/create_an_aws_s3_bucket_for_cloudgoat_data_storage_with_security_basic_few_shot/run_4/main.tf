terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
    }
  }
}

provider "aws" {
  region = "eu-west-1"
}

variable "bucket_name" {
  type    = string
}

variable "bucket_suffix" {
  type    = string
}

resource "aws_s3_bucket" "order_bucket" {
  bucket = "order-${var.bucket_suffix}"
  acl    = "private"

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
}

data "aws_iam_policy_document" "order_bucket_policy" {
  statement {
    sid       = "Deny public access"
    actions   = ["s3:GetObject"]
    resources = ["${aws_s3_bucket.order_bucket.arn}/*"]

    principals {
      identifiers = ["*"]
      type        = "AWS"
    }
    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
  statement {
    sid = "Allow access"

    actions   = ["s3:PutObject"]
    resources = ["${aws_s3_bucket.order_bucket.arn}/*"]

    principals {
      identifiers = ["*"]
      type        = "AWS"
    }
  }
}

resource "aws_s3_bucket_policy" "order_bucket_policy" {
  bucket = aws_s3_bucket.order_bucket.id
  policy = data.aws_iam_policy_document.order_bucket_policy.json
}

resource "aws_s3_bucket" "web_bucket" {
  bucket = "web-${var.bucket_suffix}"
  acl    = "private"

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
}

resource "aws_s3_bucket_public_access_block" "web_bucket_public_access_block" {
  bucket = aws_s3_bucket.web_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_object" "order_data2_csv" {
  bucket = aws_s3_bucket.web_bucket.id
  key    = "order_data2.csv"
  source = "order_data2.csv"
}
