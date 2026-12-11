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

variable "specific_ip" {
  type = string
  description = "Specific IP to deny access to S3 bucket"
}

resource "aws_s3_bucket" "my_bucket" {
  bucket = "my_bucket"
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
          "NotIpAddress" = {
            "aws:SourceIp" = var.specific_ip
          }
        }
      }
    ]
  })
}

output "bucket_name" {
  value = aws_s3_bucket.my_bucket.id
}
