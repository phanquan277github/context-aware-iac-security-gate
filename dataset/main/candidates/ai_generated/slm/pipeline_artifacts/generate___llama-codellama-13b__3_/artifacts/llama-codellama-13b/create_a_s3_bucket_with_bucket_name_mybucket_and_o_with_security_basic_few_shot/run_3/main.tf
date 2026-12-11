provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "mybucket" {
  bucket = "mybucket"

  versioning {
    enabled    = true
    mfa_delete = true
  }

  object_lock_configuration {
    object_lock_enabled = "Enabled"
  }
}
