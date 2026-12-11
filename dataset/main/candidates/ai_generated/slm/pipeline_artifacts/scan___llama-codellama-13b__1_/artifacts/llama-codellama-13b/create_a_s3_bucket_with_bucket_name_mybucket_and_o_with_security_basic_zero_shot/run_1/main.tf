// bucket with object lock enabled
resource "aws_s3_bucket" "my_bucket" {
  bucket = "mybucket"
  object_lock_configuration {
    object_lock_enabled = "Enabled"
  }
}

// object lock configuration
resource "aws_s3_bucket_object_lock_configuration" "my_bucket" {
  bucket = aws_s3_bucket.my_bucket.id
  rule {
    default_retention {
      mode = "GOVERNANCE"
      years = 1
    }
  }
}
<|im_end|>
