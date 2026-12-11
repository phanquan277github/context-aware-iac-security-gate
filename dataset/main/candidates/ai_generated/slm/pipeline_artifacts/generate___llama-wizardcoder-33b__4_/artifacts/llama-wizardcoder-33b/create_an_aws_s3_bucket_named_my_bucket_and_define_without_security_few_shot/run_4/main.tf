terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">=5.0"
    }
  }
}

provider "aws" {
  version = "5.0"
  region  = "us-west-2"  # Modify as per the requirement
}

resource "aws_s3_bucket" "main" {
  bucket = "my_bucket"

  tags = {
    Name = "my_bucket"
  }
}

resource "aws_s3_bucket_policy" "main" {
  bucket = aws_s3_bucket.main.id

  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "DenyAccessFromSpecificIP"
    Statement = [
      {
        Sid    = "DenyAccessFromSpecificIP"
        Effect = "Deny"
        Principal = "*"
        Action   = "s3:*"
        Resource = ["${aws_s3_bucket.main.arn}/*"]
        Condition = {
          IpAddress = {
            "aws:SourceIp" = "192.0.2.0"  # Modify as per the requirement
          }
        }
      }
    ]
  })
}
