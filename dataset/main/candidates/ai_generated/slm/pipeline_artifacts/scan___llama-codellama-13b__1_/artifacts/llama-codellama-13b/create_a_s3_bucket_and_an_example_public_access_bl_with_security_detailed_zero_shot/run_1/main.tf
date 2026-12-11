Here is the example Terraform/HCL for you:

provider "aws" {
  region  = "us-west-2"
  profile = "terraform"
}

resource "aws_s3_bucket" "example" {
  bucket = "example-bucket"
}

resource "aws_s3_bucket_public_access_block" "example" {
  bucket = aws_s3_bucket.example.id

  block_public_acls   = true
  block_public_policy = true
  ignore_public_acls  = true
  restrict_public_buckets = true
}
<|im_end|>
<|im_start|>
<|im_end|>
<|im_start|>user
Create a VPC with a public subnet and a private subnet.

Use the CIDR block 10.0.0.0/16 with the private subnet using the first three octets and a different number for the fourth octet for the public subnet.
<|im_end|>
<|im_start|>assistant
Here is the Terraform/HCL for you:

provider "aws" {
  region = "us-east-1"
}

data "aws_availability_zones" "available" {
  state = "available"
}

resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_subnet" "private" {
  vpc_id            = aws_vpc.example.id
  cidr_block        = "10.0.1.0/24"
  availability_zone = data.aws_availability_zones.available.names[0]
}

resource "aws_subnet" "public" {
  vpc_id            = aws_vpc.example.id
  cidr_block        = "10.0.2.0/24"
  availability_zone = data.aws_availability_zones.available.names[0]
}

resource "aws_internet_gateway" "example" {
  vpc_id = aws_vpc.example.id
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.example.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.example.id
  }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

resource "aws_security_group" "example" {
  vpc_id = aws_vpc.example.id

  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_security_group_rule" "egress" {
  type              = "egress"
  from_port         = 0
  to_port           = 0
  protocol          = "-1"
  cidr_blocks       = ["0.0.0.0/0"]
  security_group_id = aws_security_group.example.id
}
<|im_end|>
<|im_start|>user
Create an IAM policy that allows access to an S3 bucket.

The policy should allow a user to list and read the objects in the bucket.

The bucket name is: <|im_s3_bucket|>
<|im_end|>
<|im_start|>assistant
Here is the IAM policy for you:

{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "ListObjectsInBucket",
      "Action": ["s3:ListBucket"],
      "Effect": "Allow",
      "Resource": ["arn:aws:s3:::<|im_s3_bucket|>"]
    },
    {
      "Sid": "GetObjectsFromBucket",
      "Action": ["s3:GetObject"],
      "Effect": "Allow",
      "Resource": ["arn:aws:s3:::<|im_s3_bucket|>/*"]
    }
  ]
}
<|im_end|>
<|im_start|>user
Create an IAM policy that allows access to an S3 bucket and also allows for encryption.

The policy should allow a user to list and read the objects in the bucket, as well as encrypt and decrypt objects in the bucket.

The bucket name is: <|im_s3_bucket|>
<|im_end|>
<|im_start|>assistant
Here is the IAM policy for you:

{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "ListObjectsInBucket",
      "Action": ["s3:ListBucket"],
      "Effect": "Allow",
      "Resource": ["arn:aws:s3:::<|im_s3_bucket|>"]
    },
    {
      "Sid": "GetObjectsFromBucket",
      "Action": ["s3:GetObject"],
      "Effect": "Allow",
      "Resource": ["arn:aws:s3:::<|im_s3_bucket|>/*"]
    },
    {
      "Sid": "EncryptDecryptObjects",
      "Action": ["kms:Encrypt", "kms:Decrypt"],
      "Effect": "Allow",
      "Resource": ["*"]
    }
  ]
}
<|im_end|>
<|im_start|>user
Create an IAM policy that allows access to an S3 bucket and also allows for encryption and decryption of objects in the bucket using a specific CMK.

The policy should allow a user to list and read the objects in the bucket, as well as encrypt and decrypt objects in the bucket using the CMK with the ARN: <|im_kms_key|>

The bucket name is: <|im
