# This code will create an S3 bucket named 'test-bucket' with preventive destruction and private ACLs

provider "aws" {
  version = ">= 5.0"
  region  = "us-west-2"
}

variable "bucket_name" {
  description = "The name of the bucket"
  type        = string
  default     = "test-bucket"
}

resource "aws_s3_bucket" "s3_bucket" {
  bucket = var.bucket_name

  prevent_destroy = true
  acl              = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  versioning {
    enabled = true
  }

  lifecycle_rule {
    id                     = "public-access-block"
    prefix                 = ""
    block_public_acls      = true
    block_public_policy    = true
    ignore_public_acls     = true
    ignore_public_policy   = true
  }

  tags = {
    Name = var.bucket_name
  }
}

output "bucket_arn" {
  value = aws_s3_bucket.s3_bucket.arn
}
<|im_end|>
