terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.0"
    }
    local = {
      source  = "hashicorp/local"
      version = ">= 2.4"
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
  description = "Suffix to append to bucket names for uniqueness"
  type        = string
  default     = "test"
}

# Use random_pet to ensure globally unique bucket names
resource "random_pet" "cloudgoat_data_bucket_name" {
  length = 2
}

resource "random_pet" "web_data_bucket_name" {
  length = 2
}

# --- CloudGoat Data Bucket ---

resource "aws_s3_bucket" "cloudgoat_data" {
  bucket = "cloudgoat-data-${random_pet.cloudgoat_data_bucket_name.id}-${var.bucket_suffix}"

  tags = {
    Name        = "CloudGoat Data Storage"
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
  bucket = "web-data-${random_pet.web_data_bucket_name.id}-${var.bucket_suffix}"

  tags = {
    Name        = "Web Data Storage"
    Environment = "Test"
  }
}

# Create a local file to upload
resource "local_file" "order_data" {
  content  = "order_id,customer_id,product,quantity,price\n1001,C845,Laptop,1,1200\n1002,C231,Mouse,2,25"
  filename = "${path.module}/order_data2.csv"
}

# Upload the file to the web data S3 bucket
resource "aws_s3_object" "order_data" {
  bucket = aws_s3_bucket.web_data.id
  key    = "order_data2.csv"
  source = local_file.order_data.filename

  # A an etag will be created by concatenating the hash of the object's content and its key
  etag = filemd5(local_file.order_data.filename)
}

resource "aws_s3_bucket_public_access_block" "web_data" {
  bucket = aws_s3_bucket.web_data.id

  # Note: block_public_policy is false by default, which is required to attach the public policy below
  block_public_acls       = true
  ignore_public_acls      = true
  restrict_public_buckets = true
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
      "${aws_s3_bucket.web_data.arn}/*",
    ]
  }
}

resource "aws_s3_bucket_policy" "web_data" {
  bucket = aws_s3_bucket.web_data.id
  policy = data.aws_iam_policy_document.web_data_bucket_policy.json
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
