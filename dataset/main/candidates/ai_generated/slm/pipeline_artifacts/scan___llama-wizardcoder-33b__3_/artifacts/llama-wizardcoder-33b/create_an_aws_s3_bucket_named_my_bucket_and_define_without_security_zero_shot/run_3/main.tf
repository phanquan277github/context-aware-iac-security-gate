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
  region = "us-west-2"
}

variable "ip_address_to_deny" {
  type        = string
  description = "IP address to deny access"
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
        Sid    = "DenyFromSpecificIP"
        Effect = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource  = "arn:aws:s3:::${aws_s3_bucket.my_bucket.id}/*"
        Condition = {
          IpAddress = {
            "aws:SourceIp" = var.ip_address_to_deny
          }
        }
      },
    ]
  })
}

output "s3_bucket_name" {
  value = aws_s3_bucket.my_bucket.id
}
