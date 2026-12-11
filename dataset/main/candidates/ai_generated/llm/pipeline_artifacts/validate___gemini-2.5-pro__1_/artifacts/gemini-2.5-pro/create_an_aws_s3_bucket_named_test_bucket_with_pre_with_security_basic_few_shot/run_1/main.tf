terraform {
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
  region = "us-east-1" # Specify your desired AWS region
}

variable "bucket_prefix" {
  description = "The prefix for the S3 bucket name."
  type        = string
  default     = "test-bucket"
}

resource "random_string" "suffix" {
  length  = 8
  special = false
  upper   = false
}

resource "aws_s3_bucket" "secure_bucket" {
  # Bucket names must be globally unique. A random suffix is added.
  bucket = "${var.bucket_prefix}-${random_string.suffix.result}"

  # Control access permissions. "private" ensures objects are not public.
  # Note: bucket ACLs are disabled if bucket_ownership is set to BucketOwnerEnforced.
  acl = "private"

  # Prevents accidental deletion of the bucket through Terraform.
  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_s3_bucket_public_access_block" "secure_bucket_pab" {
  bucket = aws_s3_bucket.secure_bucket.id

  # Block new public ACLs and uploading public objects.
  block_public_acls = true

  # Reject calls that result in a public policy.
  block_public_policy = true

  # Ignore all public ACLs on this bucket and any objects that it contains.
  ignore_public_acls = true

  # Restrict access to this bucket to only AWS services and authorized users.
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "secure_bucket_sse" {
  bucket = aws_s3_bucket.secure_bucket.id

  rule {
    # Encryption at rest using AES256.
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_versioning" "secure_bucket_versioning" {
  bucket = aws_s3_bucket.secure_bucket.id

  # Enables versioning to protect against accidental object deletion or overwrites.
  versioning_configuration {
    status = "Enabled"
  }
}
