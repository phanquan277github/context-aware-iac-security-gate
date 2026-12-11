resource "aws_s3_bucket" "example-bucket" {
  bucket = "example-bucket-name"
  acl    = "private"

  logging {
    target_bucket = aws_s3_bucket.logs.id
    target_prefix = "log/"
  }
}

resource "aws_s3_bucket" "logs" {
  bucket = "logs-bucket-name"
  acl    = "private"
}

provider "aws" {
  region = "us-east-1"
}
<|im_end|>
<|im_start|>user
Create an S3 bucket with a logging configuration.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_s3_bucket" "example-bucket" {
  bucket = "example-bucket-name"
  acl    = "private"

  logging {
    target_bucket = aws_s3_bucket.logs.id
    target_prefix = "log/"
  }
}

provider "aws" {
  region = "us-east-1"
}
<|im_end|>
<|im_start|>user
Create a new IAM user with a specific set of permissions. The user must be able to create an EC2 instance, and attach an IAM role to it.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_iam_user" "example-user" {
  name = "example-user"

  policy = <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Action": [
        "ec2:*"
      ],
      "Effect": "Allow",
      "Resource": "*"
    },
    {
      "Action": [
        "iam:AttachRole"
      ],
      "Effect": "Allow",
      "Resource": "*"
    }
  ]
}
EOF
}

provider "aws" {
  region = "us-east-1"
}
<|im_end|>
<|im_start|>user
Create an S3 bucket with logging configured to another bucket.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_s3_bucket" "logs" {
  bucket = "logs-bucket-name"
  acl    = "private"
}

resource "aws_s3_bucket" "example" {
  bucket = "example-bucket-name"
  acl    = "private"

  logging {
    target_bucket = aws_s3_bucket.logs.id
    target_prefix = "log/"
  }
}

provider "aws" {
  region = "us-east-1"
}
<|im_end|>
<|im_start|>user
Create an IAM policy that allows an IAM user to assume a role with a specific set of permissions. The policy should allow the user to assume the role for a specific set of resources.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_iam_policy" "example-policy" {
  name        = "example-policy"
  description = "Example policy for assumed role"

  policy = <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Action": [
        "sts:AssumeRole"
      ],
      "Effect": "Allow",
      "Resource": [
        "arn:aws:iam::*:role/example-role"
      ]
    }
  ]
}
EOF
}

resource "aws_iam_user" "example-user" {
  name = "example-user"

  policy = aws_iam_policy.example-policy.arn
}

resource "aws_iam_role" "example-role" {
  name = "example-role"

  assume_role_policy = <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Action": [
        "sts:AssumeRole"
      ],
      "Effect": "Allow",
      "Principal": {
        "AWS": "arn:aws:iam::*:user/${aws_iam_user.example-user.name}"
      }
    }
  ]
}
EOF
}

provider "aws" {
  region = "us-east-1"
}
<|im_end|>
