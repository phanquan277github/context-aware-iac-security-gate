The terraform configuration for the S3 bucket with the policy to deny access from a specific IP address is:

variable "my_bucket_name" {
  type = string
}

variable "my_bucket_policy" {
  type = string
  description = "The S3 bucket policy as a JSON-formatted string"
}

resource "aws_s3_bucket" "my_bucket" {
  bucket = var.my_bucket_name
}

resource "aws_s3_bucket_policy" "my_bucket_policy" {
  bucket = aws_s3_bucket.my_bucket.id
  policy = var.my_bucket_policy
}

output "s3_bucket_name" {
  value = aws_s3_bucket.my_bucket.bucket
}

output "s3_bucket_policy" {
  value = var.my_bucket_policy
}

provider "aws" {
  region = "us-east-1"
}

locals {
  bucket_policy = jsonencode({
    Version = "2012-10-17"
    Id = "S3BucketPolicy"
    Statement = [
      {
        Sid = "IPDeny"
        Effect = "Deny"
        Principal = "*"
        Action = "s3:*"
        Resource = "arn:aws:s3:::${var.my_bucket_name}"
        Condition = {
          IpAddress = {
            "aws:SourceIp" = "123.456.789.012"
          }
        }
      }
    ]
  })
}

<|im_end|>
