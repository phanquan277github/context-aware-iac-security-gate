# Configure the AWS Provider
provider "aws" {
  region = "us-west-2"
  version = ">= 5.0"
}

# Declare Variables
variable "bucket_suffix" {
  description = "Bucket suffix for CloudGoat data and web buckets"
  type        = string
}

# Create CloudGoat Data Bucket
resource "aws_s3_bucket" "cloudgoat_data_bucket" {
  bucket = "cloudgoat-data-${var.bucket_suffix}"
  acl    = "private"

  versioning {
    enabled = true
  }
}

# Create Web Bucket
resource "aws_s3_bucket" "web_bucket" {
  bucket = "web-data-${var.bucket_suffix}"
  acl    = "public-read"

  lifecycle_rule {
    id      = "public_access"
    enabled = true

    public_access_block_configuration {
      block_public_acls       = true
      block_public_policies  = true
      ignore_public_acls      = true
      restrict_public_buckets = true
    }
  }
}

# Upload Object to Web Bucket
resource "aws_s3_bucket_object" "web_data_object" {
  bucket     = aws_s3_bucket.web_bucket.bucket
  key        = "order_data2.csv"
  source     = "./order_data2.csv"
  depends_on = [aws_s3_bucket_object.web_data_object]
}

# Create Web Bucket Policy
resource "aws_s3_bucket_policy" "web_bucket_policy" {
  bucket = aws_s3_bucket.web_bucket.bucket

  policy = <<POLICY
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Action": "s3:PutObject",
      "Effect": "Allow",
      "Resource": "${aws_s3_bucket.web_bucket.arn}/*",
      "Principal": {
        "AWS": "*"
      }
    }
  ]
}
POLICY
}
