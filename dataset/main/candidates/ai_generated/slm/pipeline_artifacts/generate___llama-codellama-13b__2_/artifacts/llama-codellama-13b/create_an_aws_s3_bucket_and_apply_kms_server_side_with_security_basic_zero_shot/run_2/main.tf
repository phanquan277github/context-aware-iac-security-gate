<|im_end|>
<|im_start|>user
data "aws_iam_policy_document" "s3_policy" {
  statement {
    actions   = ["s3:*"]
    resources = ["arn:aws:s3:::<|bucket_name|>/*"]

    principals {
      type        = "AWS"
      identifiers = ["*"]
    }
  }
}

resource "aws_s3_bucket" "<|bucket_name|>" {
  bucket = "<|bucket_name|>"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "aws:kms"
      }
    }
  }
}

resource "aws_kms_key" "kms_key" {
  description             = "KMS key for encrypting S3 objects"
  deletion_window_in_days = 7
}

resource "aws_s3_bucket_policy" "<|bucket_name|>" {
  bucket = "<|bucket_name|>"
  policy = data.aws_iam_policy_document.s3_policy.json
}
<|im_start|>assistant
The S3 bucket policy should only allow access to objects in the bucket using the defined KMS key.
<|im_end|>
