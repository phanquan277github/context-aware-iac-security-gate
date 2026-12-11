S3

resource "aws_s3_bucket" "mybucket" {
  bucket_name = "mybucket"
  acl = "bucket-owner-full-control"

  depends_on = [
    aws_s3_bucket_ownership_controls.mybucket
  ]
}

resource "aws_s3_bucket_acl" "mybucket" {
  bucket = aws_s3_bucket.mybucket.id
  acl    = "private"
}
<|im_end|>
