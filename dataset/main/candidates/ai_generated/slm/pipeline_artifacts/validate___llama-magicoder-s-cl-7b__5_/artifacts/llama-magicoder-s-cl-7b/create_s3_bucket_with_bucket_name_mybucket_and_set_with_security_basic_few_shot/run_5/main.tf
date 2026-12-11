resource "aws_s3_bucket" "secure_bucket" {
  bucket = "mybucket"
  acl    = "bucket-owner-preferred"
}

resource "aws_s3_bucket_acl" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id
  acl    = "private"
}
