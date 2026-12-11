# Provider configuration
provider "aws" {
  region = "us-west-2"
}

# Create a KMS key
resource "aws_kms_key" "example" {
  description             = "This key is used to encrypt the S3 Bucket"
  deletion_window_in_days = 30
}

# Create an S3 bucket
resource "aws_s3_bucket" "mybucket" {
  bucket = "my-bucket"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm     = "aws:kms"
        kms_master_key_id = "${aws_kms_key.example.arn}"
      }
    }
  }
}

<|im_end|>
<|im_start|>user
The generated Terraform code will be:

provider "aws" {
  region = "us-west-2"
}

resource "aws_kms_key" "example" {
  description             = "This key is used to encrypt the S3 Bucket"
  deletion_window_in_days = 30
}

resource "aws_s3_bucket" "mybucket" {
  bucket = "my-bucket"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm     = "aws:kms"
        kms_master_key_id = "${aws_kms_key.example.arn}"
      }
    }
  }
}
<|im_end|>
