In Terraform, AWS provider version 5.x is required. The configuration for S3 bucket creation and policies are as follows:

resource "aws_s3_bucket" "example" {
  bucket = "${var.bucket_suffix}-test"
  acl    = "private"

  versioning {
    enabled = true
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }
}

resource "aws_s3_bucket" "webdata" {
  bucket = "${var.bucket_suffix}-web"
  acl    = "public"

  versioning {
    enabled = true
  }

  public_access_block {
    ignore_public_acls = true
    block_public_acls = true
    block_public_policy = true
  }

  bucket_policy = <<POLICY
{
  "Version": "2012-10-17",
  "Statement": [{
      "Sid": "PublicReadForGetBucketObjects",
      "Effect": "Allow",
      "Principal": "*",
      "Action": "s3:GetObject",
      "Resource": "${aws_s3_bucket.webdata.arn}/*"
    }]
}
POLICY
}

resource "aws_s3_bucket_object" "example" {
  bucket = "${aws_s3_bucket.webdata.id}"
  key    = "order_data2.csv"
  source = "./order_data2.csv"
}

data "aws_iam_policy_document" "example" {
  statement {
    actions = ["s3:PutObject"]
    resources = ["${aws_s3_bucket.webdata.arn}/*"]
    principals {
      type        = "*"
      identifiers = ["*"]
    }
  }
}

resource "aws_s3_bucket_policy" "example" {
  bucket = "${aws_s3_bucket.webdata.id}"
  policy = "${data.aws_iam_policy_document.example.json}"
}

<|im_end|>
