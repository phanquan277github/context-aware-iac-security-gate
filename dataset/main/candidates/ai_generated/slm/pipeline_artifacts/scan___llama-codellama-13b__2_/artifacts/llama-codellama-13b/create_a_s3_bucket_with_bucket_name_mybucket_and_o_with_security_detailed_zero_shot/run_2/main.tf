You have been asked to write Terraform code that creates a S3 bucket with bucket name = "mybucket" and object lock enabled. Then, add an object lock configuration resource for the new bucket.

Your code should look something like the below:

provider "aws" {
  region = "eu-west-1"
}

resource "aws_s3_bucket" "mybucket" {
  bucket = "mybucket"
  object_lock_configuration {
    object_lock_enabled = "Enabled"
  }
}
<|im_end|>
