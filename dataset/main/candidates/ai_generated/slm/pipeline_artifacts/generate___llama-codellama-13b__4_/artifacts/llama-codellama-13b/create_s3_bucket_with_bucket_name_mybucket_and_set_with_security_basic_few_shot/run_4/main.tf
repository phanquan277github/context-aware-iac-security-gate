resource "aws_s3_bucket" "mybucket" {
  bucket = "mybucket"
  acl    = "bucket-owner-full-control"
}

resource "aws_s3_bucket_acl" "mybucket" {
  bucket = aws_s3_bucket.mybucket.id
  acl    = "private"
}
