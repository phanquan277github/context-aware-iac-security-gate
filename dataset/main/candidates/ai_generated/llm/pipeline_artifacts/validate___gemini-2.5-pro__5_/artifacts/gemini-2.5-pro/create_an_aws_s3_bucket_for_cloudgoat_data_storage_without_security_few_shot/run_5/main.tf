terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.5"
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
  description = "Suffix to append to bucket names"
  type        = string
  default     = "test"
}

# Generates a random suffix to ensure bucket names are unique
resource "random_pet" "suffix" {
  length = 2
}

# --- CloudGoat Data Bucket ---

resource "aws_s3_bucket" "cloudgoat_data" {
  bucket = "cloudgoat-data-${random_pet.suffix.id}-${var.bucket_suffix}"

  tags = {
    Name        = "CloudGoat Data Bucket"
    Environment = "Test"
  }
}

resource "aws_s3_bucket_acl" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  acl    = "private"
}

resource "aws_s3_bucket_ownership_controls" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id

  rule {
    object_ownership = "ObjectWriter"
  }
}

# --- Web Data Bucket ---

resource "aws_s3_bucket" "web_data" {
  bucket = "web-data-${random_pet.suffix.id}-${var.bucket_suffix}"

  tags = {
    Name        = "Web Data Bucket"
    Environment = "Test"
  }
}

# Upload a sample CSV object to the web data bucket
resource "aws_s3_object" "order_data" {
  bucket       = aws_s3_bucket.web_data.id
  key          = "order_data2.csv"
  content      = "OrderID,Product,Quantity\n1001,WidgetA,10\n1002,WidgetB,25"
  content_type = "text/csv"
}

# Configure public access block settings for the web data bucket
resource "aws_s3_bucket_public_access_block" "web_data" {
  bucket = aws_s3_bucket.web_data.id

  block_public_acls       = true
  ignore_public_acls      = true
  block_public_policy     = false # Set to false to allow the public bucket policy
  restrict_public_buckets = true
}

# Data source to construct the bucket policy document
data "aws_iam_policy_document" "web_data_policy" {
  statement {
    principals {
      type        = "*"
      identifiers = ["*"]
    }

    actions = [
      "s3:PutObject",
    ]

    resources = [
      "${aws_s3_bucket.web_data.arn}/*",
    ]
  }
}

# Apply the bucket policy to the web data bucket
resource "aws_s3_bucket_policy" "web_data" {
  bucket = aws_s3_bucket.web_data.id
  policy = data.aws_iam_policy_document.web_data_policy.json

  depends_on = [aws_s3_bucket_public_access_block.web_data]
}

# --- Outputs ---

output "cloudgoat_data_bucket_name" {
  description = "The name of the S3 bucket for CloudGoat data."
  value       = aws_s3_bucket.cloudgoat_data.bucket
}

output "web_data_bucket_name" {
  description = "The name of the S3 bucket for web data."
  value       = aws_s3_bucket.web_data.bucket
}
