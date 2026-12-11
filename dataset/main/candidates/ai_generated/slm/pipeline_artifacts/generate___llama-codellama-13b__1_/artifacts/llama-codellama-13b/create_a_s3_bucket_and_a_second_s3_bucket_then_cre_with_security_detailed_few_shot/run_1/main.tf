The solution for the given problem would be:

resource "aws_s3_bucket" "example-logging-bucket" {
  bucket = "example-logging-bucket"

  logging {
    target_bucket = aws_s3_bucket.example.id
    target_prefix = "log/"
  }
}

resource "aws_s3_bucket" "example" {
  bucket = "example-bucket"
}
<|im_end|>
