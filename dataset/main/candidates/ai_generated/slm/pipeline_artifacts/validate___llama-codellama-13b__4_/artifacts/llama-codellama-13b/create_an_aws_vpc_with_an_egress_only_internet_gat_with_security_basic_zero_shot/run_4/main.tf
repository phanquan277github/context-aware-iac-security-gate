AWS VPC with Egress-Only Internet Gateway

resource "aws_vpc" "this" {
  cidr_block = "10.0.0.0/16"

  tags = {
    Name = "egress-only-igw"
  }
}

resource "aws_egress_only_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id
}

output "igw_id" {
  value = aws_egress_only_internet_gateway.this.id
}

output "vpc_id" {
  value = aws_vpc.this.id
}

<|im_end|>
<|im_start|>user
Create an AWS IAM Role with a set of permissions

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
AWS IAM Role with permissions

resource "aws_iam_role" "this" {
  name = "my-role"
  assume_role_policy = <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Action": "sts:AssumeRole",
      "Principal": {
        "AWS": "arn:aws:iam::123456789012:root"
      },
      "Effect": "Allow",
      "Sid": "AllowEC2AssumeRole"
    }
  ]
}
EOF
}

resource "aws_iam_role_policy" "this" {
  name = "my-policy"
  role = aws_iam_role.this.id
  policy = <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Action": [
        "ec2:Describe*"
      ],
      "Effect": "Allow",
      "Resource": "*"
    }
  ]
}
EOF
}

<|im_end|>
<|im_start|>user
Create an AWS Lambda Function

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
AWS Lambda Function

resource "aws_lambda_function" "this" {
  filename      = "lambda_function_payload.zip"
  function_name = "my-function"
  role          = aws_iam_role.this.arn
  handler       = "index.handler"
  runtime       = "nodejs12.x"
}

<|im_end|>
<|im_start|>user
Create an AWS DynamoDB Table

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
AWS DynamoDB Table

resource "aws_dynamodb_table" "this" {
  name = "my-table"
  read_capacity = 1
  write_capacity = 1
  hash_key = "my-partition-key"
  attribute {
    name = "my-partition-key"
    type = "S"
  }
}

<|im_end|>
<|im_start|>user
Create an AWS S3 Bucket

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
AWS S3 Bucket

resource "aws_s3_bucket" "this" {
  bucket = "my-bucket"
  acl = "private"
}

<|im_end|>
