provider "aws" {
  region  = "us-west-2"
  profile = "my-profile"
}

resource "aws_s3_bucket" "mybucket" {
  bucket = "mybucket"

  # Enable versioning
  versioning {
    enabled = true
  }

  # Enable object lock
  object_lock_configuration {
    object_lock_enabled = "Enabled"
  }
}
