variable "bucket_suffix" {
  description = "Suffix for the S3 bucket names"
  type        = string
  default     = "test"
}

variable "region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

provider "aws" {
  region = var.region
}

resource "aws_s3_bucket" "cloudgoat_data_bucket" {
  bucket = "cloudgoat-data-bucket-${var.bucket_suffix}"
  acl    = "private"
}

resource "aws_s3_bucket" "web_data_bucket" {
  bucket = "web-data-bucket-${var.bucket_suffix}"
  acl    = "private"
}

resource "aws_s3_object" "order_data" {
  bucket = aws_s3_bucket.web_data_bucket.id
  key    = "order_data2.csv"
  source = "local_file_path"
}

resource "aws_s3_bucket_public_access_block" "web_data_bucket" {
  bucket = aws_s3_bucket.web_data_bucket.id

  block_public_acls       = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_policy" "web_data_bucket" {
  bucket = aws_s3_bucket.web_data_bucket.id

  policy = data.aws_iam_policy_document.bucket_policy.json
}

data "aws_iam_policy_document" "bucket_policy" {
  statement {
    actions = ["s3:PutObject"]
    effect  = "Allow"
    resources = [
      "${aws_s3_bucket.web_data_bucket.arn}/*",
    ]
    principals {
      type        = "*"
      identifiers = ["*"]
    }
  }
}
