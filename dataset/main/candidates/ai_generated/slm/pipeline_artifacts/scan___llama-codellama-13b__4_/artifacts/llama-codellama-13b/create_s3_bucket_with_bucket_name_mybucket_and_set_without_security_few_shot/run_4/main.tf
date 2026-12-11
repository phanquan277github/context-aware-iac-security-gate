resource "aws_s3_bucket" "mybucket" {
  bucket = "mybucket"
  acl = "private"
}

resource "aws_s3_bucket_ownership_controls" "mybucket" {
  bucket = aws_s3_bucket.mybucket.id

  rule {
    object_ownership = "BucketOwnerPreferred"
  }
}
