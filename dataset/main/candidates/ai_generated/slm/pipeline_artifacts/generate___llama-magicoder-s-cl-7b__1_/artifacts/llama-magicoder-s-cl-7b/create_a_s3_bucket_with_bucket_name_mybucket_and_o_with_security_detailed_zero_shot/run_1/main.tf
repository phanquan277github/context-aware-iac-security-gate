# Add required resources
resource "aws_s3_bucket" "example" {
  bucket = "mybucket"
  object_lock_configuration {
    object_lock_enabled = "Enabled"
  }
}
<|im_end|>
