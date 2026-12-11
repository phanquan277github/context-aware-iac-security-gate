provider "aws" {
  region = "us-east-1"
}

variable "bucket_name" {
  description = "Name of the S3 bucket"
  type        = string
  default     = "my_bucket"
}

variable "ip_address" {
  description = "IP address to deny access from"
  type        = string
  default     = "192.0.2.1/32"
}

resource "aws_s3_bucket" "main" {
  bucket = var.bucket_name
  versioning {
    enabled = true
  }
}

resource "aws_s3_bucket_policy" "main" {
  bucket = aws_s3_bucket.main.id
  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "S3BucketDenyPolicy"
    Statement = [
      {
        Sid       = "DenyAccess"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource  = "arn:aws:s3:::${aws_s3_bucket.main.bucket}/*"
        Condition = {
          IpAddress = {
            "aws:SourceIp" = var.ip_address
          }
        }
      }
    ]
  })
}
