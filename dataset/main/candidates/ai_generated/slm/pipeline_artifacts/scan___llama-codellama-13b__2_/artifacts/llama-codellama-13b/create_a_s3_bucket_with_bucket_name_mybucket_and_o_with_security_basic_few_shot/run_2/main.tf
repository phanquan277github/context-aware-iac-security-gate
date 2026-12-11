resource "aws_s3_bucket" "mybucket" {
  bucket = "mybucket"
}

resource "aws_s3_bucket_object_lock_configuration" "mybucket_object_lock" {
  bucket = aws_s3_bucket.mybucket.id

  object_lock_configuration {
    object_lock_enabled = "Enabled"
  }
}
