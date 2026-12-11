resource "aws_s3_bucket" "example" {
  bucket = "example-bucket"

  tags = {
    Name = "example-bucket"
  }
}

resource "aws_s3_bucket" "example-logs" {
  bucket = "example-logs"

  tags = {
    Name = "example-logs"
  }
}

resource "aws_s3_bucket_logging" "example" {
  bucket = aws_s3_bucket.example.id

  target_bucket = aws_s3_bucket.example-logs.id
  target_prefix = "log/"
}
