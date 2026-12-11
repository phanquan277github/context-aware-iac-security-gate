terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.5.0"
    }
    local = {
      source  = "hashicorp/local"
      version = ">= 2.4.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

variable "aws_region" {
  type        = string
  description = "The AWS region where resources will be created."
  default     = "us-east-1"
}

variable "bucket_suffix" {
  type        = string
  description = "A suffix to append to the S3 bucket names for differentiation."
  default     = "test"
}

variable "local_file_path" {
  type        = string
  description = "The local path to the file to be uploaded to the web data S3 bucket."
  default     = "order_data2.csv"
}

resource "random_string" "suffix" {
  length  = 8
  special = false
  upper   = false
}

resource "local_file" "order_data" {
  content  = "order_id,customer_id,product,quantity,price\n101,C832,Laptop,1,1200.00\n102,C451,Mouse,2,25.50"
  filename = var.local_file_path
}

locals {
  cloudgoat_bucket_name = "cloudgoat-data-${var.bucket_suffix}-${random_string.suffix.result}"
  web_data_bucket_name  = "web-data-${var.bucket_suffix}-${random_string.suffix.result}"
}

# S3 bucket for CloudGoat data storage
resource "aws_s3_bucket" "cloudgoat_data_bucket" {
  bucket = local.cloudgoat_bucket_name

  tags = {
    Name        = "CloudGoat Data Bucket"
    Environment = "Test"
  }
}

resource "aws_s3_bucket_ownership_controls" "cloudgoat_data_bucket_ownership" {
  bucket = aws_s3_bucket.cloudgoat_data_bucket.id
  rule {
    object_ownership = "ObjectWriter"
  }
}

resource "aws_s3_bucket_acl" "cloudgoat_data_bucket_acl" {
  depends_on = [aws_s3_bucket_ownership_controls.cloudgoat_data_bucket_ownership]

  bucket = aws_s3_bucket.cloudgoat_data_bucket.id
  acl    = "private"
}

# S3 bucket for web data storage
resource "aws_s3_bucket" "web_data_bucket" {
  bucket = local.web_data_bucket_name

  tags = {
    Name        = "Web Data Bucket"
    Environment = "Test"
  }
}

resource "aws_s3_bucket_public_access_block" "web_data_bucket_pab" {
  bucket = aws_s3_bucket.web_data_bucket.id

  block_public_acls       = true
  block_public_policy     = false # Must be false to allow a public policy
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_object" "order_data" {
  bucket = aws_s3_bucket.web_data_bucket.id
  key    = basename(local_file.order_data.filename)
  source = local_file.order_data.filename
  etag   = filemd5(local_file.order_data.filename)

  tags = {
    Name = "Order Data CSV"
  }
}

data "aws_iam_policy_document" "web_data_bucket_policy" {
  statement {
    principals {
      type        = "*"
      identifiers = ["*"]
    }

    actions = [
      "s3:PutObject",
    ]

    resources = [
      "${aws_s3_bucket.web_data_bucket.arn}/*",
    ]
  }
}

resource "aws_s3_bucket_policy" "web_data_bucket_policy" {
  bucket = aws_s3_bucket.web_data_bucket.id
  policy = data.aws_iam_policy_document.web_data_bucket_policy.json
}

# Outputs for created resources
output "cloudgoat_data_bucket_name" {
  description = "The name of the S3 bucket for CloudGoat data."
  value       = aws_s3_bucket.cloudgoat_data_bucket.bucket
}

output "cloudgoat_data_bucket_arn" {
  description = "The ARN of the S3 bucket for CloudGoat data."
  value       = aws_s3_bucket.cloudgoat_data_bucket.arn
}

output "web_data_bucket_name" {
  description = "The name of the S3 bucket for web data."
  value       = aws_s3_bucket.web_data_bucket.bucket
}

output "web_data_bucket_arn" {
  description = "The ARN of the S3 bucket for web data."
  value       = aws_s3_bucket.web_data_bucket.arn
}

output "uploaded_object_key" {
  description = "The key of the object uploaded to the web data bucket."
  value       = aws_s3_object.order_data.key
}

output "uploaded_object_etag" {
  description = "The ETag of the object uploaded to the web data bucket."
  value       = aws_s3_object.order_data.etag
}
