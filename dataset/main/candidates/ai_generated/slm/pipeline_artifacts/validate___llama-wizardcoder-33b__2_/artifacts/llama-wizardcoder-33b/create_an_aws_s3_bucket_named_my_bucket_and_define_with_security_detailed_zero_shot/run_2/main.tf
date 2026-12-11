terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "my_bucket" {
  bucket = "my_bucket"
}

resource "aws_s3_bucket_policy" "deny_specific_ip" {
  bucket = aws_s3_bucket.my_bucket.id
  policy = jsonencode({
    Version = "2012-10-17"
    Id = "MYBUCKETPOLICY"
    Statement = [
      {
        Sid = "DENYACCESSFROMSPECIFICIP"
        Effect = "Deny"
        Principal = "*"
        Action = "s3:*"
        Resource = "arn:aws:s3:::${aws_s3_bucket.my_bucket.id}/*"
        Condition = {
          IpAddress = {
            "aws:SourceIp" = "SPECIFIC_IP_ADDRESS"
          }
        }
      }
    ]
  })
}
