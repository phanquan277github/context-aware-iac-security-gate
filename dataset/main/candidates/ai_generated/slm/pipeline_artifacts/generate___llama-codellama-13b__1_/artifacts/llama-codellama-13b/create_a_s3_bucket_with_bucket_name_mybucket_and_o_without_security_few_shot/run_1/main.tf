---

## S3 Bucket

resource "aws_s3_bucket" "mybucket" {
  bucket = "mybucket"
}

## Object Lock

resource "aws_s3_bucket_object_lock_configuration" "mybucket" {
  bucket = aws_s3_bucket.mybucket.id

  object_lock_configuration {
    object_lock_enabled = "Enabled"
  }
}

---

Please let me know if this works for you.
<|im_end|>
