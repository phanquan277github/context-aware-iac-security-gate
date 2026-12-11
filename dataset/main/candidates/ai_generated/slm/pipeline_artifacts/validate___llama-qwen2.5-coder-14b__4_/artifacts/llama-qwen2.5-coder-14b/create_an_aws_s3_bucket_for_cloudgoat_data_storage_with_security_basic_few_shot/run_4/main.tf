provider "aws" {
  region = var.region
}

variable "bucket_suffix" {
  description = "Suffix for the bucket names"
  type        = string
}

variable "web_bucket_policy" {
  description = "Policy JSON for the web bucket"
  type        = string
}

variable "object_file_path" {
  description = "Local file path for the object to upload"
  type        = string
}

resource "aws_s3_bucket" "cloudgoat_bucket" {
  bucket = "cloudgoat-${var.bucket_suffix}"
  acl    = "private"

  object_ownership = "ObjectWriter"
}

resource "aws_s3_bucket" "web_data_bucket" {
  bucket = "web-data-${var.bucket_suffix}"
  acl    = "private"

  object_ownership = "ObjectWriter"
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
  source = var.object_file_path
  acl    = "public-read"
}

resource "aws_s3_bucket_policy" "web_data_bucket_policy" {
  bucket = aws_s3_bucket.web_data_bucket.id
  policy = var.web_bucket_policy
}
