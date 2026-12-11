Create an S3 bucket named "mybucket" and set the ownership control of the S3 bucket to be bucket owner preferred.

Then create an ACL resource that depends on the ownership control of the S3 bucket.
<|im_end|>
<|im_start|>model
provider "aws" {
  region = "us-east-1"
}

resource "aws_s3_bucket" "mybucket" {
  bucket        = "mybucket"
  acl           = "bucket-owner-full-control"
  force_destroy = true

  versioning {
    enabled = true
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm     = "AES256"
        kms_master_key_id = ""
      }
    }
  }
}

resource "aws_s3_bucket_acl" "mybucket_acl" {
  bucket = aws_s3_bucket.mybucket.id
  acl    = "private"

  depends_on = [aws_s3_bucket.mybucket]
}
<|im_end|>

<|im_start|>provider
aws
<|im_end|>

<|im_start|>terraform
resource "aws_s3_bucket" "mybucket" {
  bucket = "mybucket"

  acl           = "bucket-owner-full-control"
  force_destroy = true

  versioning {
    enabled = true
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm     = "AES256"
        kms_master_key_id = ""
      }
    }
  }

  tags = {
    Name = "mybucket"
  }
}

resource "aws_s3_bucket_acl" "mybucket_acl" {
  bucket = aws_s3_bucket.mybucket.id
  acl    = "private"

  depends_on = [aws_s3_bucket.mybucket]
}
<|im_end|>

<|im_start|>provider
aws
<|im_end|>

<|im_start|>terraform
resource "aws_s3_bucket" "mybucket" {
  bucket = "mybucket"

  acl           = "bucket-owner-full-control"
  force_destroy = true

  versioning {
    enabled = true
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm     = "AES256"
        kms_master_key_id = ""
      }
    }
  }

  tags = {
    Name = "mybucket"
  }
}

resource "aws_s3_bucket_acl" "mybucket_acl" {
  bucket = aws_s3_bucket.mybucket.id
  acl    = "private"

  depends_on = [aws_s3_bucket.mybucket]
}
<|im_end|>
