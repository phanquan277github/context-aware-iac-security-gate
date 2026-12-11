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
  region = "us-east-1"
}

variable "bucket_name" {
  description = "Name of the S3 bucket"
  type        = string
  default     = "my_bucket"
}

variable "ip_address" {
  description = "IP address to deny access to the S3 bucket"
  type        = string
  default     = "0.0.0.0/0" # Default denies all IPs
}

data "aws_caller_identity" "current" {}

locals {
  aws_account_id = data.aws_caller_identity.current.account_id
}

resource "aws_s3_bucket" "main" {
  bucket = var.bucket_name

  tags = {
    Name = var.bucket_name
  }
}

resource "aws_s3_bucket_policy" "main" {
  bucket = aws_s3_bucket.main.id
  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "Policy"
    Statement = [
      {
        Action   = "s3:*"
        Effect   = "Deny"
        Resource  = "${aws_s3_bucket.main.arn}/*"
        Principal = {
          "AWS" = "${local.aws_account_id}:${var.ip_address}"
        }
      },
    ]
  })
}

output "bucket_arn" {
  description = "ARN of the S3 bucket"
  value       = aws_s3_bucket.main.arn
}
