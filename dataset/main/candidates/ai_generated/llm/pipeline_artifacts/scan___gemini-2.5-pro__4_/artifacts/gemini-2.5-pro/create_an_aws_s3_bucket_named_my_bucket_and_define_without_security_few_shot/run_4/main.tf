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
  description = "AWS region for the resources."
  type        = string
  default     = "us-east-1"
}

variable "bucket_name" {
  description = "Name for the S3 bucket. Must be globally unique and not contain underscores."
  type        = string
  default     = "my-tf-policy-test-bucket-12345"
}

variable "denied_ip_address" {
  description = "The IP address (in CIDR notation) to deny access to the S3 bucket."
  type        = string
  default     = "8.8.8.8/32"
}

# Create an S3 bucket. Bucket names must be globally unique.
resource "aws_s3_bucket" "main" {
  bucket = var.bucket_name

  tags = {
    Name      = var.bucket_name
    ManagedBy = "Terraform"
  }
}

# Block all public access to the bucket
resource "aws_s3_bucket_public_access_block" "main" {
  bucket                  = aws_s3_bucket.main.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Attach a policy to the S3 bucket to deny access from a specific IP
resource "aws_s3_bucket_policy" "deny_ip" {
  bucket = aws_s3_bucket.main.id

  # Use the jsonencode function to create the policy document from HCL
  policy = jsonencode({
    Version = "2012-10-17",
    Id      = "DenyIPAccessPolicy",
    Statement = [
      {
        Sid       = "DenyAccessFromSpecificIP",
        Effect    = "Deny",
        Principal = "*",
        Action    = "s3:*",
        Resource = [
          aws_s3_bucket.main.arn,
          "${aws_s3_bucket.main.arn}/*"
        ],
        Condition = {
          IpAddress = {
            "aws:SourceIp" = var.denied_ip_address
          }
        }
      }
    ]
  })
}

output "bucket_id" {
  description = "The ID (name) of the S3 bucket."
  value       = aws_s3_bucket.main.id
}

output "bucket_arn" {
  description = "The ARN of the S3 bucket."
  value       = aws_s3_bucket.main.arn
}
