# Terraform
provider "aws" {
  region  = "us-west-2"
  profile = "default"
}

resource "aws_s3_bucket" "example" {
  bucket = "my-tf-test-bucket"
  acl    = "log-delivery-write"

  logging {
    target_bucket = "${aws_s3_bucket.log_bucket.id}"
    target_prefix = "log/"
  }
}

resource "aws_s3_bucket" "log_bucket" {
  bucket = "my-log-bucket"
}
<|im_end|>
