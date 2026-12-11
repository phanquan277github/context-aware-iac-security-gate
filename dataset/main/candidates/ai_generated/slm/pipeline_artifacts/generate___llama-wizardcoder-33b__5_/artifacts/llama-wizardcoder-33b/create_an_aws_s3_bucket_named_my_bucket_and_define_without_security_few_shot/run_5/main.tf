terraform  {
  required_version  ">=1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">=5.0"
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
  description = "Name of the S3 bucket"
  type        = string
  default     = "my_bucket"
}

variable "deny_ip" {
  description = "IP address to deny access to the S3 bucket"
  type        = string
  default     = "8.8.8.8"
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
    Id      = "IPDenyPolicy"
    Statement = [
      {
        Sid       = "IPDeny"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource  = "${aws_s3_bucket.main.arn}/*"
        Condition = {
          "NotIpAddress" = {
            "aws:SourceIp" = [var.deny_ip]
          }
        }
      }
    ]
  })
}

output "bucket_arn" {
  description = "ARN of the S3 bucket"
  value       = aws_s3_bucket.main.arn
}
