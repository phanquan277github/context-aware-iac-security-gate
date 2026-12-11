provider "aws" {
  region = "us-east-1"
  version = "~> 5.0"
}

variable "bucket_suffix" {
  default = "test"
}

resource "aws_s3_bucket" "cloudgoat_data_storage" {
  bucket = "cloudgoat-data-storage-${var.bucket_suffix}"
  acl    = "private"
}

resource "aws_s3_bucket" "web_data_storage" {
  bucket = "web-data-storage-${var.bucket_suffix}"
  acl    = "private"

  object_ownership_controls {
    object_ownership = "ObjectWriter"
  }

  policy = data.aws_iam_policy_document.web_data_storage.json
}

resource "aws_s3_bucket_public_access_block" "web_data_storage" {
  bucket = aws_s3_bucket.web_data_storage.id

  ignore_public_acls = true
  block_public_acls   = true
  restrict_public_buckets = true
}

data "aws_iam_policy_document" "web_data_storage" {
  statement {
    actions = ["s3:PutObject"]
    principals {
      type        = "AWS"
      identifiers = ["*"]
    }
    resources = ["${aws_s3_bucket.web_data_storage.arn}/*"]
  }
}

resource "aws_s3_bucket_object" "object" {
  bucket = aws_s3_bucket.web_data_storage.id
  key    = "order_data2.csv"
  source = "./order_data2.csv"
}
