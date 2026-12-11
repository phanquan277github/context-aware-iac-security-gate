resource "aws_s3_bucket" "secure_bucket" {
  bucket = "mybucket"
  object_lock_configuration {
    object_lock_enabled = "Enabled"
  }
}
