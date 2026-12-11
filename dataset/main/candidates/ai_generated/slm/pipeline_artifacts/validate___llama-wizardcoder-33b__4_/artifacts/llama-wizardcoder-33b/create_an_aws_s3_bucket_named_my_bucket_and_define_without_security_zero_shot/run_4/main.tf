terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
  required_version = ">= 1.5.0"
}

provider "aws" {
  region = "us-west-2" // update with your desired region
}

variable "allowed_ip" {
  type        = string
  description = "The IP address to be allowed in the S3 bucket policy"
  default     = "0.0.0.0" // update with your desired IP address
}

resource "aws_s3_bucket" "example" {
  bucket = "my_bucket"
}

resource "aws_s3_bucket_policy" "example" {
  bucket = aws_s3_bucket.example.id
  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "MYBUCKETPOLICY"
    Statement = [
      {
        Sid       = "DenySpecificIP"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource  = [
          "${aws_s3_bucket.example.arn}",
          "${aws_s3_bucket.example.arn}/*",
        ]
        Condition = {
          IpAddress = {
            "aws:SourceIp" = var.allowed_ip
          }
        }
      },
    ]
  })
}
