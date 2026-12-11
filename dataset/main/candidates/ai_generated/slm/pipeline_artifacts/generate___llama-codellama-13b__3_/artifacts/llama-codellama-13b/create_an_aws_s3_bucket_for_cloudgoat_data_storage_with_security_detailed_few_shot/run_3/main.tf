variable "bucket_suffix" {
  default = "test"
}

resource "aws_s3_bucket" "cloudgoat_data" {
  bucket = "cloudgoat-data-${var.bucket_suffix}"
  acl = "private"
  owner_id = "ObjectWriter"
}

resource "aws_s3_bucket" "cloudgoat_web_data" {
  bucket = "cloudgoat-web-data-${var.bucket_suffix}"
  acl = "private"
}

resource "aws_s3_bucket_object" "order_data2" {
  bucket = aws_s3_bucket.cloudgoat_web_data.id
  key = "order_data2.csv"
  source = "./order_data2.csv"
  etag = filemd5("./order_data2.csv")
}

resource "aws_s3_bucket_public_access_block" "cloudgoat_web_data" {
  bucket = aws_s3_bucket.cloudgoat_web_data.id

  block_public_acls = true
  block_public_policy = true
  ignore_public_acls = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_policy" "cloudgoat_web_data" {
  bucket = aws_s3_bucket.cloudgoat_web_data.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid = "Allow put objects"
        Effect = "Allow"
        Principal = "*"
        Action = "s3:PutObject"
        Resource = "${aws_s3_bucket.cloudgoat_web_data.arn}/*"
      }
    ]
  })
}
