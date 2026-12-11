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

# --- Variables ---

variable "aws_region" {
  description = "AWS region for all resources."
  type        = string
  default     = "us-east-1"
}

variable "bucket_suffix" {
  description = "Suffix to append to the bucket names."
  type        = string
  default     = "test"
}

variable "order_data_file_path" {
  description = "Local path for the order data CSV file."
  type        = string
  default     = "order_data2.csv"
}

# --- Local Resources ---

# Creates a random string to ensure S3 bucket names are unique.
resource "random_string" "bucket_prefix" {
  length  = 8
  special = false
  upper   = false
}

# Creates a dummy local file for upload demonstration.
resource "local_file" "order_data" {
  content  = "OrderID,CustomerID,Product,Quantity,Price\n1,101,WidgetA,2,10.00\n2,102,WidgetB,1,15.50"
  filename = var.order_data_file_path
}

# --- CloudGoat Data S3 Bucket ---

resource "aws_s3_bucket" "cloudgoat_data" {
  bucket = "cloudgoat-data-${random_string.bucket_prefix.result}-${var.bucket_suffix}"

  tags = {
    Name        = "cloudgoat-data-bucket"
    Environment = "Training"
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

# --- Web Data S3 Bucket ---

resource "aws_s3_bucket" "web_data" {
  bucket = "web-data-${random_string.bucket_prefix.result}-${var.bucket_suffix}"

  tags = {
    Name        = "web-data-bucket"
    Environment = "Training"
  }
}

# Uploads the local CSV file to the web data bucket.
resource "aws_s3_object" "order_data" {
  bucket       = aws_s3_bucket.web_data.id
  key          = "order_data2.csv"
  source       = local_file.order_data.filename
  content_type = "text/csv"
  etag         = filemd5(local_file.order_data.filename) # Ensures re-upload if file changes.
}

# Configures public access settings for the web data bucket.
resource "aws_s3_bucket_public_access_block" "web_data" {
  bucket = aws_s3_bucket.web_data.id

  block_public_acls       = true
  block_public_policy     = false # Set to false to allow the public policy below
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Defines the policy document to allow public PutObject actions.
data "aws_iam_policy_document" "web_data_public_put" {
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

# Attaches the bucket policy to the web data bucket.
resource "aws_s3_bucket_policy" "web_data" {
  bucket = aws_s3_bucket.web_data.id
  policy = data.aws_iam_policy_document.web_data_public_put.json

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
