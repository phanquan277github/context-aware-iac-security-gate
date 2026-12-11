provider "aws" {
  version = ">= 5.0"
  region  = "us-west-2"
}

variable "denied_ip" {
  type        = string
  description = "IP address to deny access"
}

resource "aws_s3_bucket" "my_bucket" {
  bucket = "my_bucket"

  versioning {
    enabled = true
  }

  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "S3PolicyId"
    Statement = [
      {
        Sid    = "IPAllow"
        Effect = "Deny"
        Action = "s3:*",
        Resource = aws_s3_bucket.my_bucket.arn,
        Condition {
          IpAddress = {
            aws:SourceIp = var.denied_ip
          }
        }
      }
    ]
  })
}

output "bucket_arn" {
  value = aws_s3_bucket.my_bucket.arn
}
