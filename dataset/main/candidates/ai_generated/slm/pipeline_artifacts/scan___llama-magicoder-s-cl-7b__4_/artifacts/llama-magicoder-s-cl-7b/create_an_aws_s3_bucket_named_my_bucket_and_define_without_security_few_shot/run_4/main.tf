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

variable "denied_ip" {
  description = "IP address to deny access to the S3 bucket"
  type        = string
}

data "aws_canonical_user_id" "current" {
  provider = aws
}

resource "aws_s3_bucket" "main" {
  bucket = var.bucket_name

  tags = {
    Name = var.bucket_name
  }
}

resource "aws_s3_bucket_policy" "main" {
  bucket = aws_s3_bucket.main.bucket
  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "Policy1"
    Statement = [
      {
        Action   = "*"
        Effect   = "Deny"
        Principal = {
          CanonicalUser = "${data.aws_canonical_user_id.current.id}"
        }
        Resource = "arn:aws:s3:::${aws_s3_bucket.main.bucket}/*"
        Condition {
          NotIpAddress = {
            aws:SourceIp = var.denied_ip
          }
        }
      },
    ]
  })
}

output "bucket_arn" {
  description = "ARN of the S3 bucket"
  value       = aws_s3_bucket.main.arn
}
