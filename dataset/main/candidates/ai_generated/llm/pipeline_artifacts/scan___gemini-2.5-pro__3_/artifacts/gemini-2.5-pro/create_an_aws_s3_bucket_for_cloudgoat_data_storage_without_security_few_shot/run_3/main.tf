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
      version = ">= 2.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

# Variables for configurable values
variable "aws_region" {
  description = "AWS region for the resources."
  type        = string
  default     = "us-east-1"
}

variable "bucket_suffix" {
  description = "A suffix to append to the bucket names."
  type        = string
  default     = "test"
}

variable "local_file_path" {
  description = "Local path for the dummy order data file."
  type        = string
  default     = "./order_data2.csv"
}

# A random suffix to ensure bucket name uniqueness
resource "random_pet" "suffix" {
  length = 2
}

# Create a dummy local file to upload.
# In a real scenario, this file would already exist.
resource "local_file" "order_data" {
  content  = "order_id,customer_id,product,quantity,price\n101,C837,Laptop,1,1200.00\n102,C549,Mouse,2,25.50\n"
  filename = var.local_file_path
}

# --- CloudGoat S3 Bucket ---

resource "aws_s3_bucket" "cloudgoat_data" {
  bucket = "cloudgoat-data-${random_pet.suffix.id}-${var.bucket_suffix}"

  tags = {
    Name        = "CloudGoat Data Bucket"
    Environment = "Test"
  }
}

resource "aws_s3_bucket_acl" "cloudgoat_data_acl" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  acl    = "private"
}

resource "aws_s3_bucket_ownership_controls" "cloudgoat_data_ownership" {
  bucket = aws_s3_bucket.cloudgoat_data.id

  rule {
    object_ownership = "ObjectWriter"
  }
}

# --- Web Data S3 Bucket ---

resource "aws_s3_bucket" "web_data" {
  bucket = "web-data-${random_pet.suffix.id}-${var.bucket_suffix}"

  tags = {
    Name        = "Web Data Bucket"
    Environment = "Test"
  }
}

# Upload an object to the web data bucket
resource "aws_s3_object" "order_data" {
  bucket = aws_s3_bucket.web_data.id
  key    = "order_data2.csv"
  source = local_file.order_data.filename
  etag   = filemd5(local_file.order_data.filename)

  # Explicitly depend on the policy to ensure it's applied before the upload if needed
  depends_on = [aws_s3_bucket_policy.web_data_policy]
}

# Configure public access block for the web data bucket
resource "aws_s3_bucket_public_access_block" "web_data_pab" {
  bucket = aws_s3_bucket.web_data.id

  block_public_acls       = true
  block_public_policy     = false # Must be false to allow the public policy
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Data source to construct the bucket policy
data "aws_iam_policy_document" "web_data_policy_doc" {
  statement {
    sid    = "AllowPublicPutObject"
    effect = "Allow"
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

# Apply the bucket policy to allow public PutObject actions
resource "aws_s3_bucket_policy" "web_data_policy" {
  bucket = aws_s3_bucket.web_data.id
  policy = data.aws_iam_policy_document.web_data_policy_doc.json

  # Depends on the public access block to ensure it's configured first
  depends_on = [aws_s3_bucket_public_access_block.web_data_pab]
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

output "web_data_bucket_arn" {
  description = "The ARN of the S3 bucket for web data."
  value       = aws_s3_bucket.web_data.arn
}

output "uploaded_object_url" {
  description = "The S3 URL of the uploaded object."
  value       = "s3://${aws_s3_bucket.web_data.bucket}/${aws_s3_object.order_data.key}"
}
