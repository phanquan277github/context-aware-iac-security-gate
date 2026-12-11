AWS provider

provider "aws" {
  region = "us-east-1"
  profile = "myprofile"
}

# S3 Bucket with object lock
resource "aws_s3_bucket" "mybucket" {
  bucket = "mybucket"
  object_lock_configuration {
    object_lock_enabled = "Enabled"
  }
}
<|im_end|>
