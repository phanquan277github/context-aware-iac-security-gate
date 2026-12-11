provider "aws" {
  region = var.region
}

resource "aws_s3_bucket" "my_bucket" {
  bucket = "my_bucket"
}

resource "aws_s3_bucket_policy" "my_bucket_policy" {
  bucket = aws_s3_bucket.my_bucket.id

  policy = jsonencode({
    "Version": "2012-10-17",
    "Id": "DenySpecificIP",
    "Statement": [
      {
        "Sid": "DenySpecificIP",
        "Effect": "Deny",
        "Principal": "*",
        "Action": "s3:*",
        "Resource": [
          "${aws_s3_bucket.my_bucket.arn}",
          "${aws_s3_bucket.my_bucket.arn}/*"
        ],
        "Condition": {
          "IpAddress": {
            "aws:SourceIp": var.denied_ip
          }
        }
      }
    ]
  })
}

variable "region" {
  description = "AWS region"
  default     = "us-west-2"
}

variable "denied_ip" {
  description = "IP address to deny access from"
  default     = "192.168.1.1/32"
}
