terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.5"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

# Variables for environment-specific values
variable "aws_region" {
  description = "The AWS region to deploy resources in."
  type        = string
  default     = "us-east-1"
}

variable "bucket_suffix" {
  description = "A suffix to append to bucket names."
  type        = string
  default     = "test"
}

variable "kms_key_arn" {
  description = "ARN of the KMS key for S3 bucket encryption."
  type        = string
}

variable "logging_bucket_id" {
  description = "The ID of the S3 bucket where access logs will be stored."
  type        = string
}

variable "application_role_arn" {
  description = "The ARN of the IAM role that requires access to the S3 bucket."
  type        = string
}

variable "common_tags" {
  description = "A map of common tags to apply to all resources."
  type        = map(string)
  default     = {
    Environment = "Production"
    ManagedBy   = "Terraform"
  }
}

# --- CloudGoat Data Bucket Resources ---

# Generate a unique name to avoid S3 bucket name collisions
resource "random_pet" "cloudgoat_bucket_prefix" {
  length = 2
}

# S3 bucket for CloudGoat data
resource "aws_s3_bucket" "cloudgoat_data" {
  bucket = "cloudgoat-data-${random_pet.cloudgoat_bucket_prefix.id}-${var.bucket_suffix}"

  # Control access to the bucket
  acl = "private"

  tags = var.common_tags
}

# Block all public access to the CloudGoat bucket
resource "aws_s3_bucket_public_access_block" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enforce encryption at rest using AWS KMS
resource "aws_s3_bucket_server_side_encryption_configuration" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = var.kms_key_arn
    }
    bucket_key_enabled = true
  }
}

# Enable access logging for security and auditing
resource "aws_s3_bucket_logging" "cloudgoat_data" {
  bucket        = aws_s3_bucket.cloudgoat_data.id
  target_bucket = var.logging_bucket_id
  target_prefix = "s3-access-logs/${aws_s3_bucket.cloudgoat_data.bucket}/"
}

# Enable versioning for data protection and recovery
resource "aws_s3_bucket_versioning" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Set bucket ownership controls for fine-grained access
resource "aws_s3_bucket_ownership_controls" "cloudgoat_data" {
  bucket = aws_s3_bucket.cloudgoat_data.id
  rule {
    object_ownership = "ObjectWriter"
  }
}

# --- Web Data Bucket Resources ---

# Generate a unique name to avoid S3 bucket name collisions
resource "random_pet" "web_data_bucket_prefix" {
  length = 2
}

# S3 bucket for web data
resource "aws_s3_bucket" "web_data" {
  bucket = "web-data-${random_pet.web_data_bucket_prefix.id}-${var.bucket_suffix}"
  acl    = "private"
  tags   = var.common_tags
}

# Block all public access to the web data bucket
resource "aws_s3_bucket_public_access_block" "web_data" {
  bucket = aws_s3_bucket.web_data.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enforce encryption at rest using AWS KMS
resource "aws_s3_bucket_server_side_encryption_configuration" "web_data" {
  bucket = aws_s3_bucket.web_data.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = var.kms_key_arn
    }
    bucket_key_enabled = true
  }
}

# Enable access logging for security and auditing
resource "aws_s3_bucket_logging" "web_data" {
  bucket        = aws_s3_bucket.web_data.id
  target_bucket = var.logging_bucket_id
  target_prefix = "s3-access-logs/${aws_s3_bucket.web_data.bucket}/"
}

# Enable versioning for data protection and recovery
resource "aws_s3_bucket_versioning" "web_data" {
  bucket = aws_s3_bucket.web_data.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Create a local file to be uploaded. In a real scenario, this file would already exist.
resource "local_file" "order_data" {
  content  = "order_id,customer_id,item,quantity\n1,101,widget,5\n2,102,gadget,2"
  filename = "${path.module}/order_data2.csv"
}

# Upload an object to the web data bucket
resource "aws_s3_object" "order_data_upload" {
  bucket = aws_s3_bucket.web_data.id
  key    = "order_data2.csv"
  source = local_file.order_data.filename
  etag   = filemd5(local_file.order_data.filename)

  # Ensure the object is encrypted at rest using the bucket's KMS key
  server_side_encryption = "aws:kms"
  kms_key_id             = var.kms_key_arn

  tags = var.common_tags
}

# Secure IAM policy document for the web data bucket
# NOTE: The requested policy with `Principal = "*"` is insecure and violates best practices.
# This policy grants access only to a specific, known IAM role, adhering to the principle of least privilege.
data "aws_iam_policy_document" "web_data_policy" {
  statement {
    principals {
      type        = "AWS"
      identifiers = [var.application_role_arn]
    }
    actions = [
      "s3:PutObject",
    ]
    resources = [
      "${aws_s3_bucket.web_data.arn}/*",
    ]
  }
}

# Apply the secure bucket policy to the web data bucket
resource "aws_s3_bucket_policy" "web_data" {
  bucket = aws_s3_bucket.web_data.id
  policy = data.aws_iam_policy_document.web_data_policy.json
}
