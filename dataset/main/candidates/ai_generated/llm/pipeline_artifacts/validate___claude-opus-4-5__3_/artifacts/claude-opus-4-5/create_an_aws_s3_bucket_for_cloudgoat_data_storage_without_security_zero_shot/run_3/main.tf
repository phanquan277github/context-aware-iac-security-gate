terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

variable "aws_region" {
  description = "AWS region for resource deployment"
  type        = string
  default     = "us-east-1"
}

variable "bucket_suffix" {
  description = "Suffix to append to bucket names for uniqueness"
  type        = string
  default     = "test"
}

variable "local_file_path" {
  description = "Local file path for the order_data2.csv file"
  type        = string
  default     = "./order_data2.csv"
}

locals {
  cloudgoat_bucket_name = "cloudgoat-data-storage-${var.bucket_suffix}"
  web_data_bucket_name  = "web-data-storage-${var.bucket_suffix}"
}

# CloudGoat Data Storage Bucket
resource "aws_s3_bucket" "cloudgoat_data" {
  bucket = local.cloudgoat_bucket_name

  tags = {
    Name        = "CloudGoat Data Storage"
    Environment = var.bucket_suffix
  }
}

resource "aws_s3_bucket_ownership_controls" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id

  rule {
    object_ownership = "ObjectWriter"
  }
}

resource "aws_s3_bucket_acl" "cloudgoat_data" {
  depends_on = [aws_s3_bucket_ownership_controls.cloudgoat_data]

  bucket = aws_s3_bucket.cloudgoat_data.id
  acl    = "private"
}

# Web Data Storage Bucket
resource "aws_s3_bucket" "web_data" {
  bucket = local.web_data_bucket_name

  tags = {
    Name        = "Web Data Storage"
    Environment = var.bucket_suffix
  }
}

resource "aws_s3_bucket_ownership_controls" "web_data" {
  bucket = aws_s3_bucket.web_data.id

  rule {
    object_ownership = "ObjectWriter"
  }
}

resource "aws_s3_bucket_acl" "web_data" {
  depends_on = [aws_s3_bucket_ownership_controls.web_data]

  bucket = aws_s3_bucket.web_data.id
  acl    = "private"
}

# Public Access Block for Web Data Bucket
resource "aws_s3_bucket_public_access_block" "web_data" {
  bucket = aws_s3_bucket.web_data.id

  block_public_acls       = true
  ignore_public_acls      = true
  restrict_public_buckets = true
  block_public_policy     = false
}

# Upload order_data2.csv to Web Data Bucket
resource "aws_s3_object" "order_data" {
  bucket = aws_s3_bucket.web_data.id
  key    = "order_data2.csv"
  source = var.local_file_path

  depends_on = [aws_s3_bucket_public_access_block.web_data]
}

# Bucket Policy for Web Data Bucket
resource "aws_s3_bucket_policy" "web_data" {
  bucket = aws_s3_bucket.web_data.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "AllowPublicPutObject"
        Effect    = "Allow"
        Principal = "*"
        Action    = "s3:PutObject"
        Resource  = "${aws_s3_bucket.web_data.arn}/*"
      }
    ]
  })

  depends_on = [aws_s3_bucket_public_access_block.web_data]
}

# Outputs
output "cloudgoat_bucket_id" {
  description = "ID of the CloudGoat data storage bucket"
  value       = aws_s3_bucket.cloudgoat_data.id
}

output "cloudgoat_bucket_arn" {
  description = "ARN of the CloudGoat data storage bucket"
  value       = aws_s3_bucket.cloudgoat_data.arn
}

output "web_data_bucket_id" {
  description = "ID of the web data storage bucket"
  value       = aws_s3_bucket.web_data.id
}

output "web_data_bucket_arn" {
  description = "ARN of the web data storage bucket"
  value       = aws_s3_bucket.web_data.arn
}

output "uploaded_object_key" {
  description = "Key of the uploaded order_data2.csv object"
  value       = aws_s3_object.order_data.key
}
