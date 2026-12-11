variable "bucket_suffix" {
  description = "Suffix for the S3 bucket names"
  type        = string
  default     = "test"
}

resource "aws_s3_bucket" "main_data" {
  bucket = "cloudgoat-data-bucket-${var.bucket_suffix}"
  acl           = "private"
  force_destroy = true

  tags = {
    Name = "main-data"
  }
}

resource "aws_s3_bucket" "web_data" {
  bucket = "cloudgoat-web-bucket-${var.bucket_suffix}"
  acl           = "private"
  force_destroy = true

  tags = {
    Name = "web-data"
  }
}

resource "aws_s3_bucket_object" "web_data_object" {
  bucket = aws_s3_bucket.web_data.id
  key    = "order_data2.csv"
  source = "/path/to/order_data2.csv"
}

resource "aws_s3_bucket_public_access_block" "web_data" {
  bucket = aws_s3_bucket.web_data.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_policy" "web_data" {
  bucket = aws_s3_bucket.web_data.id
  policy = jsonencode({
    Version = "2012-10-17"
    Id      = "PutObjectPolicy"
    Statement = [
      {
        Action   = "s3:PutObject"
        Effect   = "Allow"
        Resource = "arn:aws:s3:::${aws_s3_bucket.web_data.id}/*"
        Principal = "*"
      },
    ]
  })
}
