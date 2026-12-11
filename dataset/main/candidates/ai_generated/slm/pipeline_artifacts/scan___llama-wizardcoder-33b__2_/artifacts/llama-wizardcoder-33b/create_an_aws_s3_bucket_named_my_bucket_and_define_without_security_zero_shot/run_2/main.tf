terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
  required_version = ">= 1.5"
}

provider "aws" {
  region = "us-west-2"  # Specify your desired region
}

variable "bucket_name" {
  description = "The name of the S3 bucket"
  type        = string
  default     = "my_bucket"
}

variable "deny_ip_address" {
  description = "The IP address to deny access"
  type        = string
  default     = "1.2.3.4"  # Specify your desired IP address
}

resource "aws_s3_bucket" "my_bucket" {
  bucket = var.bucket_name
}

resource "aws_s3_bucket_policy" "my_bucket_policy" {
  bucket = aws_s3_bucket.my_bucket.id
  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "MyBucketPolicy"
    Statement = [
      {
        Sid = "DenyFromSpecificIP"
        Effect = "Deny"
        Principal = "*"
        Action = "s3:*"
        Resource = "arn:aws:s3:::${aws_s3_bucket.my_bucket.id}/*"
        Condition = {
          IpAddress = {
            "aws:SourceIp" = var.deny_ip_address
          }
        }
      }
    ]
  })
}
