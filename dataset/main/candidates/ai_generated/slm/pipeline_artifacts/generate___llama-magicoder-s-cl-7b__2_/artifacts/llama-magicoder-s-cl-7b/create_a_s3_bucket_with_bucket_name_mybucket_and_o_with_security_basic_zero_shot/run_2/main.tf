provider "aws" {
  region = "us-west-2"
  access_key = "..."
  secret_key = "..."
}

resource "aws_s3_bucket" "example" {
  bucket = "mybucket"
  acl    = "private"

  object_lock_configuration {
    object_lock_enabled = "Enabled"
  }
}
<|im_end|>
