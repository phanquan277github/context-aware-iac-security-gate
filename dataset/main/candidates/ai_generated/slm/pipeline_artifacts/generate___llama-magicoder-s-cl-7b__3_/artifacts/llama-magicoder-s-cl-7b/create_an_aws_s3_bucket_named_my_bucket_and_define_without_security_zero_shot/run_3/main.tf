terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
  required_version = ">= 1.5.0"
}

provider "aws" {
  region = "us-east-1"
}

variable "bucket_name" {
  type        = string
  description = "The name of the S3 bucket"
}

variable "ip_address" {
  type        = string
  description = "The IP address from which access is denied"
}

resource "aws_s3_bucket" "example" {
  bucket = var.bucket_name
  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "S3PolicyId"
    Statement = [
      {
        Sid    = "DenyAccess"
        Effect = "Deny"
        Principal = {
          AWS = "*"
        }
        Action  = "s3:GetObject"
        Resource = "arn:aws:s3:::${var.bucket_name}/*"
        Condition {
          NotIpAddress = {
            aws:SourceIp = var.ip_address
          }
        }
      }
    ]
  })
}

output "bucket_url" {
  description = "URL of the created S3 bucket"
  value       = aws_s3_bucket.example.bucket_domain_name
}
