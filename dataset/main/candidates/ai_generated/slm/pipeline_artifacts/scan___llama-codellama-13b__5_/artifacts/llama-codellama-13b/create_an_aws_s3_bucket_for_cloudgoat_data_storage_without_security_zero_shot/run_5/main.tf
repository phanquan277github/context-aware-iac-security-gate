Please provide a Terraform HCL code that creates a AWS S3 bucket and uploads a local file to the bucket using the AWS S3 provider.

Here is the resource configuration:

* Bucket name is "test-bucket" + "-" + "${var.suffix}"
* Bucket ACL is private
* Bucket owner is "ObjectWriter"
* Bucket is located in "us-east-1" region
* File "order_data2.csv" will be uploaded to the web data bucket
* Public access block settings are enabled for web data bucket:
    - Ignore public ACLs
    - Block public ACLs
    - Restrict public buckets

The following variable is provided:

* suffix (string): "test"

<|im_end|>
<|im_start|>user
resource "aws_s3_bucket" "test-bucket" {
  bucket = "test-bucket-${var.suffix}"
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

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_s3_bucket_object" "order_data" {
  bucket  = aws_s3_bucket.test-bucket.id
  key     = "order_data2.csv"
  source  = "order_data2.csv"
  acl     = "private"
  content_type = "text/csv"
}

resource "aws_s3_bucket_public_access_block" "test-bucket" {
  bucket = aws_s3_bucket.test-bucket.id
  block_public_acls = true
  block_public_policy = true
  ignore_public_acls = true
  restrict_public_buckets = true
}

<|im_end|>
<|im_start|>assistant

Please provide a Terraform HCL code that creates a AWS S3 bucket policy that allows "s3:PutObject" action for all principals on the "test-bucket" objects.

Here is the resource configuration:

* Bucket name is "test-bucket"
* Bucket policy allows "s3:PutObject" action for all principals on the "test-bucket" objects

<|im_end|>
<|im_start|>user
resource "aws_s3_bucket_policy" "test-bucket" {
  bucket = "test-bucket"

  policy = <<POLICY
{
  "Version": "2012-10-17",
  "Id": "PutObjectPolicy",
  "Statement": [
    {
      "Sid": "AllowPutObject",
      "Effect": "Allow",
      "Principal": "*",
      "Action": "s3:PutObject",
      "Resource": [
        "arn:aws:s3:::test-bucket/*"
      ]
    }
  ]
}
POLICY
}
<|im_end|>
<|im_start|>assistant

Please provide a Terraform HCL code that creates a AWS IAM role that allows "s3:PutObject" action for all S3 buckets.

Here is the resource configuration:

* IAM role name is "test-role"
* IAM role policy allows "s3:PutObject" action for all S3 buckets

<|im_end|>
<|im_start|>user
resource "aws_iam_role" "test-role" {
  name = "test-role"
  assume_role_policy = <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": {
        "Service": "s3.amazonaws.com"
      },
      "Action": "sts:AssumeRole"
    }
  ]
}
EOF
}

resource "aws_iam_role_policy" "test-policy" {
  name = "test-policy"
  role = aws_iam_role.test-role.id
  policy = <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": "s3:PutObject",
      "Resource": "*"
    }
  ]
}
EOF
}
<|im_end|>
<|im_start|>assistant

Please provide a Terraform HCL code that creates a AWS IAM policy that allows "s3:PutObject" action for all S3 buckets.

Here is the resource configuration:

* IAM policy name is "test-policy"
* IAM policy allows "s3:PutObject" action for all S3 buckets

<|im_end|>
<|im_start|>user
resource "aws_iam_policy" "test-policy" {
  name = "test-policy"
  policy = <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": "s3:PutObject",
      "Resource": "*"
    }
  ]
}
EOF
}
<|im_end|>
<|im_start|>assistant

Please provide a Terraform HCL code that creates a AWS IAM user with a policy that allows "s3:PutObject" action for all S3 buckets.

Here is the resource configuration:

* IAM user name is "test-user"
* IAM user has "test-policy" as their managed policy

<|im_end|>
<|im_start|>user
resource "aws_iam_user" "test-user" {
  name = "test-user"
  path = "/system/"
}

resource "aws_iam_user_policy" "test-policy" {
  name = "test-policy"
  user = aws_iam_user.test-user.name
  policy = <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": "s3:PutObject",
      "Resource": "*"
    }
  ]
}
EOF
}
<|im_end|>
<|im_start|>assistant

Please provide a Terraform HCL code that creates a AWS S3 bucket with a bucket policy that allows "s3:PutObject" action for the "test-user" IAM user on all objects in the bucket.

Here is the resource configuration:

* Bucket name is "test-bucket"
* Bucket policy allows "s3:PutObject" action for the "test-user" IAM user on all objects in the bucket

<|im_end|>
<|im_start|>user
resource "aws_s3_bucket" "test-bucket" {
  bucket = "test-bucket"

  policy = <<POLICY
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": {
        "AWS": "arn:aws:iam::${data.aws_caller_identity.current.account_id}:user/${aws_iam_user.test-user.name}"
      },
      "Action": "s3:PutObject",
      "Resource": "arn:aws:s3:::${aws_s3_bucket.test-bucket.id}/*"
    }
  ]
}
POLICY
}
<|im_end|>
<|im_start|>assistant

Please provide a Terraform HCL code that creates a AWS S3 bucket policy that allows "s3:PutObject" action for the "test-user" IAM user on all objects in the "test-bucket" bucket.

Here is the resource configuration:

* Bucket name is "test-bucket"
* Bucket policy allows "s3:PutObject" action for the "test-user" IAM user on all objects in the "test-bucket" bucket

<|im_end|>
<|im_start|>user
resource "aws_s3_bucket_policy" "test-bucket" {
  bucket = "test-bucket"

  policy = <<POLICY
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": {
        "AWS": "arn:aws:iam::${data.aws_caller_identity.current.account_id}:user/${aws_iam_user.test-user.name}"
      },
      "Action": "s3:PutObject",
      "Resource": "arn:aws:s3:::${aws_s3_bucket.test-bucket.id}/*"
    }
  ]
}
POLICY
}
<|im_end|>
<|im_start|>assistant

Please provide a Terraform HCL code that creates a AWS IAM user with a policy that allows "s3:PutObject" action for the "test-bucket" S3 bucket.

Here is the resource configuration:

* IAM user name is "test-user"
* IAM user has "test-policy" as their managed policy

<|im_end|>
<|im_start|>user
resource "aws_iam_user" "test-user" {
  name = "test-user"
  path = "/system/"
}

resource "aws_iam_user_policy" "test-policy" {
  name = "test-policy"
  user = aws_iam_user.test-user.name
  policy = <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": "s3:PutObject",
      "Resource": "arn:aws:s3:::test-bucket"
    }
  ]
}
EOF
}
<|im_end|>
