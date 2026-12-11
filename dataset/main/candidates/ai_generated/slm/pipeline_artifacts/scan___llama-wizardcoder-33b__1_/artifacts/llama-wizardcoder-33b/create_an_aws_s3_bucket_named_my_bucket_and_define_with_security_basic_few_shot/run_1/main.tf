provider "aws" {
  region  = "us-west-2"
}

variable "bucket_name" {
  type    = string
  default = "my_bucket"
}

variable "denied_cidr" {
  type    = string
  default = "11.22.33.44/32"  # replace with your specific IP address
}

resource "aws_s3_bucket" "my_bucket" {
  bucket = var.bucket_name
}

resource "aws_s3_bucket_policy" "my_bucket_policy" {
  bucket = aws_s3_bucket.my_bucket.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid = "DenySpecificCIDR"
        Effect = "Deny"
        Principal = "*"
        Action = "s3:*"
        Resource = "arn:aws:s3:::${aws_s3_bucket.my_bucket.id}/*"
        Condition = {
          IpAddress = {
            "aws:SourceIp" = var.denied_cidr
          }
        }
      }
    ]
  })
}
