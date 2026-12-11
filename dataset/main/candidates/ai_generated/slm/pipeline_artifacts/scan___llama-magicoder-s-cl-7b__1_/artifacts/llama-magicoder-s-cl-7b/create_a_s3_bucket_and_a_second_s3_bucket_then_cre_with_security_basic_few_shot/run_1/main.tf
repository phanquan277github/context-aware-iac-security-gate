provider "aws" {
  region = "us-west-2"
}

resource "aws_s3_bucket" "example" {
  bucket = "my_bucket"
  acl    = "private"

  tags = {
    Name        = "My bucket"
    Environment = "Production"
  }
}

resource "aws_s3_bucket" "example_logging" {
  bucket = "my_logging_bucket"
  acl    = "log-delivery-write"

  versioning {
    enabled = true
  }

  logging {
    target_bucket = "${aws_s3_bucket.example.id}"
    target_prefix = "log/"
  }

  tags = {
    Name        = "Logging bucket"
    Environment = "Production"
  }
}
