terraform {
  required_providers {
    aws = {
      version = ">= 5.0"
    }
  }
  required_version = ">= 1.5.0"
}

provider "aws" {
  region = "your-region"
}

variable "bucket_suffix" {
  description = "Bucket suffix"
  type        = string
  default     = "test"
}

variable "local_file_path" {
  description = "Local file path for upload"
  type        = string
  default     = "/path/to/your/file.csv"
}

resource "aws_s3_bucket" "bucket1" {
  bucket = "bucket-${var.bucket_suffix}"
  acl           = "private"
  versioning {
    enabled = true
  }
  tags = {
    Name        = "bucket1"
  }
}

resource "aws_s3_bucket" "bucket2" {
  bucket = "bucket-${var.bucket_suffix}-web"
  acl           = "private"
  versioning {
    enabled = true
  }
  tags = {
    Name        = "bucket2"
  }
}

resource "aws_s3_bucket_object" "object" {
  bucket = aws_s3_bucket.bucket2.bucket
  key    = "order_data2.csv"
  source = var.local_file_path
}

resource "aws_s3_bucket_public_access_block" "bucket2" {
  bucket = aws_s3_bucket.bucket2.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

data "aws_iam_policy_document" "bucket_policy" {
  statement {
    actions   = ["s3:PutObject"]
    resources = ["${aws_s3_bucket.bucket2.arn}/*"]

    principals {
      type        = "*"
      identifiers = ["*"]
    }
  }
}

resource "aws_s3_bucket_policy" "bucket2" {
  bucket = aws_s3_bucket.bucket2.id
  policy = data.aws_iam_policy_document.bucket_policy.json
}
