provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "mybucket" {
  bucket = "mybucket"
  acl    = "private"

  ownership_controls {
    rule {
      object_ownership = "BucketOwnerPreferred"
    }
  }
}
