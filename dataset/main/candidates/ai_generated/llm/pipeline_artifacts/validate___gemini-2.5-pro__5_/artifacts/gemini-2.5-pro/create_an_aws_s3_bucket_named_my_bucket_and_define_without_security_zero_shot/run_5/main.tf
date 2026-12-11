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
  description = "The AWS region where resources will be created."
  type        = string
  default     = "us-east-1"
}

variable "bucket_name" {
  description = "The name of the S3 bucket. Must be globally unique."
  type        = string
  default     = "my-terraform-bucket-ip-deny-example"
}

variable "denied_ip_address" {
  description = "The IP address in CIDR notation to deny access from (e.g., '203.0.113.10/32')."
  type        = string
  default     = "203.0.113.10/32"
}

resource "aws_s3_bucket" "this" {
  bucket = var.bucket_name
}

resource "aws_s3_bucket_policy" "deny_ip_access" {
  bucket = aws_s3_bucket.this.id

  policy = jsonencode({
    Version = "2012-10-17",
    Id      = "DenySpecificIPAccess",
    Statement = [
      {
        Sid       = "IPDeny",
        Effect    = "Deny",
        Principal = "*",
        Action    = "s3:*",
        Resource = [
          aws_s3_bucket.this.arn,
          "${aws_s3_bucket.this.arn}/*",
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

output "s3_bucket_id" {
  description = "The ID (name) of the created S3 bucket."
  value       = aws_s3_bucket.this.id
}

output "s3_bucket_arn" {
  description = "The ARN of the created S3 bucket."
  value       = aws_s3_bucket.this.arn
}

output "s3_bucket_policy" {
  description = "The JSON policy document attached to the S3 bucket."
  value       = aws_s3_bucket_policy.deny_ip_access.policy
  sensitive   = true
}
