provider "aws" {
  region = var.aws_region
}

variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
}

variable "bucket_suffix" {
  description = "Bucket suffix for CloudGoat buckets"
  type        = string
  default     = "test"
}

variable "object_file_path" {
  description = "Path to local file to be uploaded to S3"
  type        = string
  default     = "./order_data2.csv"
}

resource "aws_s3_bucket" "cloudgoat_data" {
  bucket = "cloudgoat-data-${var.bucket_suffix}"
  acl    = "private"
  owner  = "ObjectWriter"

  tags = {
    Name        = "CloudGoat Data Bucket"
    Environment = "Dev"
  }
}

resource "aws_s3_bucket" "cloudgoat_web" {
  bucket = "cloudgoat-web-${var.bucket_suffix}"
  acl    = "private"
  owner  = "ObjectWriter"

  tags = {
    Name        = "CloudGoat Web Bucket"
    Environment = "Dev"
  }
}

resource "aws_s3_bucket_object" "order_data_csv" {
  bucket       = aws_s3_bucket.cloudgoat_web.id
  key          = "order_data2.csv"
  source       = var.object_file_path
  content_type = "application/csv"
  acl          = "private"
  owner        = "ObjectWriter"
}

resource "aws_s3_bucket_public_access_block" "cloudgoat_web" {
  bucket = aws_s3_bucket.cloudgoat_web.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_policy" "order_data_csv" {
  bucket = aws_s3_bucket.cloudgoat_web.id

  policy = <<EOF
{
  "Id": "PutObjectPolicy",
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "AllowPutObject",
      "Effect": "Allow",
      "Principal": "*",
      "Action": "s3:PutObject",
      "Resource": "arn:aws:s3:::${aws_s3_bucket.cloudgoat_web.id}/*"
    }
  ]
}
EOF
}
