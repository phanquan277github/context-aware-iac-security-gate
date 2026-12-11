# Required Terraform version
terraform {
  required_version = ">= 0.12.0"
}

# AWS provider
provider "aws" {
  region = "us-west-2"
}

# S3 Bucket
resource "aws_s3_bucket" "my_bucket" {
  bucket = "my-bucket"

  # Public Access Block
  public_access_block {
    block_public_acls   = true
    block_public_policy = true
    ignore_public_acls  = true
    restrict_public_buckets = true
  }
}
<|im_end|>
# If the request includes a requirement to enable encryption, use:
# resource "aws_s3_bucket" "my_bucket" {
#   bucket = "my-bucket"
#   ...
#   server_side_encryption_configuration {
#     rule {
#       apply_server_side_encryption_by_default {
#         sse_algorithm = "AES256"
#       }
#     }
#   }
# }

# If the request includes a requirement to use AWS KMS, use:
# resource "aws_s3_bucket" "my_bucket" {
#   bucket = "my-bucket"
#   ...
#   server_side_encryption_configuration {
#     rule {
#       apply_server_side_encryption_by_default {
#         kms_master_key_id = "alias/my-key"
#         sse_algorithm     = "aws:kms"
#       }
#     }
#   }
# }
