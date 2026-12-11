provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "s3_bucket" {
  bucket = var.bucket_name
  acl    = "private"

  tags = {
    Name = "Test"
  }
}

resource "aws_s3_bucket" "s3_bucket_web" {
  bucket = var.bucket_name_web
  acl    = "private"

  tags = {
    Name = "Web"
  }
}

resource "aws_s3_bucket_object" "object" {
  bucket       = aws_s3_bucket_web.s3_bucket_web.bucket
  key          = "order_data2.csv"
  source       = "./order_data2.csv"
  etag         = filemd5("./order_data2.csv")
}

resource "aws_s3_bucket_policy" "bucket_policy" {
  bucket = aws_s3_bucket_web.s3_bucket_web.bucket

  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "PutObjectPolicy"
    Statement = [
      {
        Sid    = "AllowPutObject"
        Effect = "Allow"
        Principal = "*"
        Action = ["s3:PutObject"]
        Resource = [
          "${aws_s3_bucket_web.s3_bucket_web.arn}/*",
        ]
      },
    ]
  })
}
