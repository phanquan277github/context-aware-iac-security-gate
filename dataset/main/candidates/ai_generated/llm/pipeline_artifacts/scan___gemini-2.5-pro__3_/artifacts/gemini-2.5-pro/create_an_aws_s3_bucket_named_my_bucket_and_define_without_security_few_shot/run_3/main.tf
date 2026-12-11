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
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
}

variable "bucket_name" {
  description = "Name of the S3 bucket. Must be globally unique."
  type        = string
  default     = "my-unique-bucket-for-ip-denial"
}

variable "denied_ip_address" {
  description = "The specific IP address (with CIDR) to deny access from."
  type        = string
  default     = "192.0.2.1/32"
}

# Create an S3 bucket
resource "aws_s3_bucket" "main" {
  bucket = var.bucket_name

  tags = {
    Name = var.bucket_name
  }
}

# Define and attach the S3 bucket policy
resource "aws_s3_bucket_policy" "deny_ip" {
  bucket = aws_s3_bucket.main.id

  # Use jsonencode to create the policy document
  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "DenyIPAccess"
    Statement = [
      {
        Sid       = "DenyIPAccessStatement"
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
      },
    ]
  })
}

output "bucket_id" {
  description = "The name of the S3 bucket"
  value       = aws_s3_bucket.main.id
}

output "bucket_arn" {
  description = "The ARN of the S3 bucket"
  value       = aws_s3_bucket.main.arn
}

output "bucket_domain_name" {
  description = "The domain name of the S3 bucket"
  value       = aws_s3_bucket.main.bucket_regional_domain_name
}
