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
  region = "your_region"
}

variable "ip_block" {
  type = string
  description = "The IP address or IP block to deny access to."
}

resource "aws_s3_bucket" "my_bucket" {
  bucket = "my_bucket"
}

resource "aws_s3_bucket_policy" "deny_ip" {
  bucket = aws_s3_bucket.my_bucket.id
  policy = jsonencode({
    Version = "2012-10-17"
    Id = "DenyIP"
    Statement = [
      {
        Sid    = "Deny all access"
        Effect = "Deny"
        Principal = "*"
        Action = "*"
        Resource = aws_s3_bucket.my_bucket.arn
        Condition {
          NotIpAddress = {
            aws:SourceIp = var.ip_block
          }
        }
      }
    ]
  })
}

output "bucket_name" {
  value = aws_s3_bucket.my_bucket.id
}
