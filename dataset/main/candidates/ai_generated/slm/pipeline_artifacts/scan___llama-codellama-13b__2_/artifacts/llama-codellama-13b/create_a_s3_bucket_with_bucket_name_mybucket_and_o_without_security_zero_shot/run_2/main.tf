resource "aws_s3_bucket" "mybucket" {
  bucket = "mybucket"
  object_lock_configuration {
    object_lock_enabled = "Enabled"
  }
}
<|im_end|>
<|im_start|>user
Create an SQS queue with a queue name = "myqueue" and 10,000 message retention period.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_sqs_queue" "myqueue" {
  name = "myqueue"
  message_retention_seconds = 10000
}
<|im_end|>
<|im_start|>user
Create an S3 bucket with bucket name = "mybucket" and SSE-KMS encryption using AWS managed keys (AWS/S3). Then, add a bucket policy resource for the new bucket to allow read-only access for any authenticated AWS user.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_s3_bucket" "mybucket" {
  bucket = "mybucket"
  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = "aws/s3"
        sse_algorithm     = "aws:kms"
      }
    }
  }
}
resource "aws_s3_bucket_policy" "mybucket" {
  bucket = aws_s3_bucket.mybucket.id
  policy = <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "AllowReadOnlyAccess",
      "Effect": "Allow",
      "Principal": "*",
      "Action": "s3:GetObject",
      "Resource": "${aws_s3_bucket.mybucket.arn}/*"
    }
  ]
}
EOF
}
<|im_end|>
<|im_start|>user
Create an EC2 instance with the following configuration:

- Instance type = m5.large
- Subnet ID = subnet-12345678
- Security group IDs = sg-12345678
- IAM instance profile = myinstanceprofile
- Instance name = myinstance

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_instance" "myinstance" {
  instance_type = "m5.large"
  subnet_id     = "subnet-12345678"
  vpc_security_group_ids = [
    "sg-12345678"
  ]
  iam_instance_profile = "myinstanceprofile"
  tags = {
    Name = "myinstance"
  }
}
<|im_end|>
<|im_start|>user
Create a DynamoDB table with the following configuration:

- Table name = mytable
- Hash key = myhashkey
- Hash key type = String
- Write capacity = 10
- Read capacity = 10

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_dynamodb_table" "mytable" {
  name         = "mytable"
  hash_key     = "myhashkey"
  billing_mode = "PROVISIONED"
  write_capacity = 10
  read_capacity = 10
}
<|im_end|>
<|im_start|>user
Create an IAM role with the following configuration:

- Role name = myrole
- Assume role policy = Allow EC2 instances in account
- Role description = "Role for myinstance"

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_iam_role" "myrole" {
  name        = "myrole"
  description = "Role for myinstance"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      }
    ]
  })
}
<|im_end|>
<|im_start|>user
Create a VPC with the following configuration:

- VPC name = myvpc
- VPC CIDR block = 10.0.0.0/16
- Public subnet CIDR block = 10.0.1.0/24
- Private subnet CIDR block = 10.0.2.0/24

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_vpc" "myvpc" {
  cidr_block = "10.0.0.0/16"
  tags = {
    Name = "myvpc"
  }
}
resource "aws_subnet" "public" {
  vpc_id            = aws_vpc.myvpc.id
  cidr_block        = "10.0.1.0/24"
  availability_zone = "us-west-2a"
  tags = {
    Name = "myvpc-public"
  }
}
resource "aws_subnet" "private" {
  vpc_id            = aws_vpc.myvpc.id
  cidr_block        = "10.0.2.0/24"
  availability_zone = "us-west-2b"
  tags = {
    Name = "myvpc-private"
  }
}
<|im_end|>
<|im_start|>user
Create an IAM user with the following configuration:

- User name = myuser
- User password = mypassword
- Access key age = 90 days
- User policy = Allow access to S3 bucket "mybucket" in account

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_iam_user" "myuser" {
  name = "myuser"
  password = "mypassword"
  access_key_last_used_days = 90
}
resource "aws_iam_user_policy" "myuser" {
  name = "myuser-s3-bucket"
  user = aws_iam_user.myuser.name
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "s3:GetObject",
          "s3:ListBucket"
        ]
        Effect = "Allow"
        Resource = [
          aws_s3_bucket.mybucket.arn,
          "${aws_s3_bucket.mybucket.arn}/*"
        ]
      }
    ]
  })
}
<|im_end|>
