provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "mybucket" {
  bucket = "mybucket"
  object_lock_configuration {
    object_lock_enabled = true
  }
}
<|im_end|>
