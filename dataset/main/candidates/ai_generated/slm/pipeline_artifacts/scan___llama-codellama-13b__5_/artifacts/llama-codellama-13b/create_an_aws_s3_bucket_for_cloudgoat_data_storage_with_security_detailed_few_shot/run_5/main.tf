AWS S3 bucket for CloudGoat data storage, with a dynamic bucket name incorporating the bucket_suffix "test" from a variable. Configure the bucket with private ACLs and ownership controls for ObjectWriter access. Set up another S3 bucket for web data storage with a similar dynamic name. Upload an object 'order_data2.csv' to the web data bucket from a local file path. Implement public access block settings for the web data bucket to ignore public ACLs, block public ACLs, and restrict public buckets. Lastly, create a bucket policy allowing 's3:PutObject' action for all principals on the web data bucket's objects.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>im_end|>
### AWS S3 bucket for CloudGoat data storage, with a dynamic bucket name incorporating the bucket_suffix "test" from a variable.

resource "aws_s3_bucket" "cloudgoat-data-test" {
  bucket = "${local.bucket_name_data_test}"
  acl    = "private"
  tags = {
    Name        = "cloudgoat-data-test"
    Environment = "Test"
  }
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

### Configure the bucket with private ACLs and ownership controls for ObjectWriter access.

data "aws_iam_policy_document" "cloudgoat-data-test-bucket-policy-document" {
  statement {
    sid = "cloudgoat-data-test-bucket-policy-document"
    effect = "Allow"
    actions = [
      "s3:*Object*"
    ]
    resources = [
      "arn:aws:s3:::${local.bucket_name_data_test}/*"
    ]
    principals {
      identifiers = [
        "arn:aws:iam::${var.aws_account_id}:user/ObjectWriter"
      ]
      type = "AWS"
    }
  }
}

resource "aws_s3_bucket_policy" "cloudgoat-data-test-bucket-policy" {
  bucket = "${aws_s3_bucket.cloudgoat-data-test.id}"
  policy = "${data.aws_iam_policy_document.cloudgoat-data-test-bucket-policy-document.json}"
}

### Set up another S3 bucket for web data storage with a similar dynamic name.

resource "aws_s3_bucket" "cloudgoat-web-test" {
  bucket = "${local.bucket_name_web_test}"
  acl    = "private"
  tags = {
    Name        = "cloudgoat-web-test"
    Environment = "Test"
  }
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

### Upload an object 'order_data2.csv' to the web data bucket from a local file path.

resource "aws_s3_bucket_object" "cloudgoat-web-test-order-data-2-csv" {
  bucket = "${aws_s3_bucket.cloudgoat-web-test.id}"
  key    = "order_data2.csv"
  source = "/home/ubuntu/cloudgoat/order_data2.csv"
  etag   = "${filemd5("/home/ubuntu/cloudgoat/order_data2.csv")}"
}

### Implement public access block settings for the web data bucket to ignore public ACLs, block public ACLs, and restrict public buckets.

resource "aws_s3_bucket_public_access_block" "cloudgoat-web-test-public-access-block" {
  bucket = "${aws_s3_bucket.cloudgoat-web-test.id}"
  ignore_public_acls      = true
  block_public_acls       = true
  block_public_policy     = true
  restrict_public_buckets = true
}

### Lastly, create a bucket policy allowing 's3:PutObject' action for all principals on the web data bucket's objects.

data "aws_iam_policy_document" "cloudgoat-web-test-bucket-policy-document" {
  statement {
    sid = "cloudgoat-web-test-bucket-policy-document"
    effect = "Allow"
    actions = [
      "s3:PutObject"
    ]
    resources = [
      "arn:aws:s3:::${local.bucket_name_web_test}/*"
    ]
    principals {
      identifiers = ["*"]
      type        = "AWS"
    }
  }
}

resource "aws_s3_bucket_policy" "cloudgoat-web-test-bucket-policy" {
  bucket = "${aws_s3_bucket.cloudgoat-web-test.id}"
  policy = "${data.aws_iam_policy_document.cloudgoat-web-test-bucket-policy-document.json}"
}
<|im_end|>
<|im_start|>assistant
AWS S3 bucket for CloudGoat data storage, with a dynamic bucket name incorporating the bucket_suffix "test" from a variable. Configure the bucket with private ACLs and ownership controls for ObjectWriter access. Set up another S3 bucket for web data storage with a similar dynamic name. Upload an object 'order_data2.csv' to the web data bucket from a local file path. Implement public access block settings for the web data bucket to ignore public ACLs, block public ACLs, and restrict public buckets. Lastly, create a bucket policy allowing 's3:PutObject' action for all principals on the web data bucket's objects.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
