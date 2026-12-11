terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.1.0"
    }
    local = {
      source  = "hashicorp/local"
      version = ">= 2.1.0"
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

resource "random_id" "unique" {
  byte_length = 4
}

resource "local_file" "order_data" {
  content  = "order_id,product,quantity,price\n1,Laptop,1,1200\n2,Mouse,2,25\n3,Keyboard,1,75"
  filename = "${path.module}/order_data2.csv"
}

locals {
  cloudgoat_bucket_name = "cloudgoat-data-${var.bucket_suffix}-${random_id.unique.hex}"
  web_data_bucket_name  = "web-data-${var.bucket_suffix}-${random_id.unique.hex}"
}

# S3 Bucket for CloudGoat data storage
resource "aws_s3_bucket" "cloudgoat_data" {
  bucket = local.cloudgoat_bucket_name
}

resource "aws_s3_bucket_ownership_controls" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  rule {
    object_ownership = "ObjectWriter"
  }
}

resource "aws_s3_bucket_acl" "cloudgoat_data" {
  depends_on = [aws_s3_bucket_ownership_controls.cloudgoat_data]
  bucket     = aws_s3_bucket.cloudgoat_data.id
  acl        = "private"
}

# S3 Bucket for web data storage
resource "aws_s3_bucket" "web_data" {
  bucket = local.web_data_bucket_name
}

resource "aws_s3_bucket_public_access_block" "web_data" {
  bucket = aws_s3_bucket.web_data.id

  block_public_acls       = true
  ignore_public_acls      = true
  block_public_policy     = false
  restrict_public_buckets = false
}

resource "aws_s3_object" "order_data_upload" {
  bucket = aws_s3_bucket.web_data.id
  key    = "order_data2.csv"
  source = local_file.order_data.filename
  etag   = filemd5(local_file.order_data.filename)
}

data "aws_iam_policy_document" "web_data_put_policy" {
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

resource "aws_s3_bucket_policy" "web_data" {
  depends_on = [aws_s3_bucket_public_access_block.web_data]
  bucket     = aws_s3_bucket.web_data.id
  policy     = data.aws_iam_policy_document.web_data_put_policy.json
}

output "cloudgoat_bucket_id" {
  description = "The ID (name) of the CloudGoat S3 bucket."
  value       = aws_s3_bucket.cloudgoat_data.id
}

output "cloudgoat_bucket_arn" {
  description = "The ARN of the CloudGoat S3 bucket."
  value       = aws_s3_bucket.cloudgoat_data.arn
}

output "web_data_bucket_id" {
  description = "The ID (name) of the web data S3 bucket."
  value       = aws_s3_bucket.web_data.id
}

output "web_data_bucket_arn" {
  description = "The ARN of the web data S3 bucket."
  value       = aws_s3_bucket.web_data.arn
}

output "web_data_object_url" {
  description = "The URL for the uploaded order data object."
  value       = "s3://${aws_s3_object.order_data_upload.bucket}/${aws_s3_object.order_data_upload.key}"
}
