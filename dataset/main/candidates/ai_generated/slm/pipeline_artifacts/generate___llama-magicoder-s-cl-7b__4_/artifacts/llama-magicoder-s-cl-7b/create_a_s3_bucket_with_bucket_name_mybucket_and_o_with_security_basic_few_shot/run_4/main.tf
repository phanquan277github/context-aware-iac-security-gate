resource "aws_s3_bucket" "my_bucket" {
  bucket = "mybucket"

  # Enable object lock
  object_lock_configuration {
    object_lock_enabled = "Enabled"
  }
}
