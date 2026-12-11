resource "aws_s3_bucket" "secure_bucket" {
  bucket = "mybucket"
}

resource "aws_s3_bucket_acl" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id
  acl    = "private"
}

resource "aws_s3_bucket_ownership_controls" "secure_bucket" {
  bucket = aws_s3_bucket.secure_bucket.id

  expected_bucket_owner = "bucket-owner-id"
}
