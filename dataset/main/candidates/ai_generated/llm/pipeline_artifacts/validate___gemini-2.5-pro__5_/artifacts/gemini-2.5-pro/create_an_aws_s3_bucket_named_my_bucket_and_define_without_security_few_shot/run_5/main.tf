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

variable "bucket_name_prefix" {
  description = "The prefix for the S3 bucket name. A random suffix will be added to ensure uniqueness."
  type        = string
  default     = "my-bucket"
}

variable "denied_ip_address" {
  description = "The specific IPv4 address (in CIDR notation) to deny access from."
  type        = string
  default     = "192.0.2.1/32" # Example IP from RFC 5737 (TEST-NET-1)
}

# S3 bucket names must be globally unique. A random suffix is added to the prefix.
resource "random_string" "bucket_suffix" {
  length  = 8
  special = false
  upper   = false
}

# Create the S3 bucket
resource "aws_s3_bucket" "main" {
  bucket = "${var.bucket_name_prefix}-${random_string.bucket_suffix.result}"

  tags = {
    Name      = "${var.bucket_name_prefix}-${random_string.bucket_suffix.result}"
    ManagedBy = "Terraform"
  }
}

# Define and attach the S3 bucket policy
resource "aws_s3_bucket_policy" "deny_ip_access" {
  bucket = aws_s3_bucket.main.id

  # Use jsonencode to construct the IAM policy document
  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "DenyIPAccessPolicy"
    Statement = [
      {
        Sid       = "DenyAccessFromSpecificIP"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource = [
          aws_s3_bucket.main.arn,
          "${aws_s3_bucket.main.arn}/*",
        ]
        Condition = {
          IpAddress = {
            "aws:SourceIp" = var.denied_ip_address
          }
        }
      }
    ]
  })
}

output "bucket_name" {
  description = "The globally unique name of the S3 bucket."
  value       = aws_s3_bucket.main.id
}

output "bucket_arn" {
  description = "The ARN of the S3 bucket."
  value       = aws_s3_bucket.main.arn
}
