# Terraform VPC
resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
}

# Public Subnet
resource "aws_subnet" "public" {
  vpc_id     = aws_vpc.example.id
  cidr_block = "10.0.1.0/24"
}

# Private Subnet
resource "aws_subnet" "private" {
  vpc_id     = aws_vpc.example.id
  cidr_block = "10.0.2.0/24"
}
<|im_end|>
<|im_start|>

# AWS Security Group
resource "aws_security_group" "example" {
  name        = "allow_all"
  description = "Allow all inbound traffic"
  vpc_id      = aws_vpc.example.id

  ingress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}
<|im_end|>
<|im_start|>

# AWS IAM role
resource "aws_iam_role" "example" {
  name = "example_name"

  assume_role_policy = <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Action": "sts:AssumeRole",
      "Principal": {
        "Service": "ec2.amazonaws.com"
      },
      "Effect": "Allow",
      "Sid": ""
    }
  ]
}
EOF
}

# AWS IAM role policy
resource "aws_iam_role_policy" "example" {
  name = "example_name"
  role = aws_iam_role.example.id

  policy = <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Action": [
        "s3:ListBucket"
      ],
      "Effect": "Allow",
      "Resource": "arn:aws:s3:::example_bucket"
    }
  ]
}
EOF
}
<|im_end|>
<|im_start|>

# AWS EC2 instance
resource "aws_instance" "example" {
  ami           = "ami-0abcdef1234567890"
  instance_type = "t2.micro"
  subnet_id     = aws_subnet.public.id
  security_groups = [aws_security_group.example.id]
  iam_instance_profile = aws_iam_instance_profile.example.id
}
<|im_end|>
# Please replace above dummy values with actual values

Please review the Terraform code and provide the necessary changes to achieve ZERO failures across all Checkov (CKV_AWS_*, CKV2_AWS_*) and Trivy (AVD-AWS-*) security checks.
