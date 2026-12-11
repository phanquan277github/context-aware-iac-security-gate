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
  description = "The AWS region to create resources in."
  type        = string
  default     = "us-east-1"
}

variable "bucket_name" {
  description = "The name of the S3 bucket."
  type        = string
  default     = "my-unique-s3-bucket-name-for-ip-deny"
}

variable "denied_ip_address" {
  description = "The specific IP address (in CIDR notation) to deny access from."
  type        = string
  validation {
    condition     = can(cidrhost(var.denied_ip_address, 0))
    error_message = "The denied_ip_address must be a valid CIDR block (e.g., '192.0.2.1/32')."
  }
}

resource "aws_s3_bucket" "main" {
  bucket = var.bucket_name
}

resource "aws_s3_bucket_policy" "deny_ip_access" {
  bucket = aws_s3_bucket.main.id

  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "DenySpecificIPPolicy"
    Statement = [
      {
        Sid       = "DenyIPAddress"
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

output "bucket_id" {
  description = "The name of the S3 bucket."
  value       = aws_s3_bucket.main.id
}

output "bucket_arn" {
  description = "The ARN of the S3 bucket."
  value       = aws_s3_bucket.main.arn
}

output "bucket_policy" {
  description = "The JSON policy applied to the S3 bucket."
  value       = aws_s3_bucket_policy.deny_ip_access.policy
}
