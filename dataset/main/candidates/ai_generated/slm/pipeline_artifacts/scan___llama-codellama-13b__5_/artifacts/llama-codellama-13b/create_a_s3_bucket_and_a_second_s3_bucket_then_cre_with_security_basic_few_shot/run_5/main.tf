resource "aws_s3_bucket" "my_bucket" {
  bucket = "my-bucket"
}

resource "aws_s3_bucket" "log_bucket" {
  bucket = "log-bucket"
}

resource "aws_s3_bucket_logging" "logging" {
  bucket = aws_s3_bucket.my_bucket.id
  target_bucket = aws_s3_bucket.log_bucket.id
  target_prefix = "log/"
}

output "log_bucket_arn" {
  value = aws_s3_bucket.log_bucket.arn
}
<|im_end|>
