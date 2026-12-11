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
  region = "us-west-2"
}

variable "denied_ip" {
  type        = string
  description = "IP address to be denied access to the S3 bucket"
}

resource "aws_s3_bucket" "my_bucket" {
  bucket = "my_bucket"
}

resource "aws_s3_bucket_policy" "my_bucket_policy" {
  bucket = aws_s3_bucket.my_bucket.id
  policy = jsonencode({
    Id = "DenyIPAddress"
    Version = "2012-10-17"
    Statement = [
      {
        Sid = "DenyIPAddressStatement"
        Effect = "Deny"
        Principal = "*"
        Action = "s3:*"
        Resource = "arn:aws:s3:::my_bucket/*"
        Condition = {
          IpAddress = {
            "aws:SourceIp" = var.denied_ip
          }
        }
      }
    ]
  })
}
