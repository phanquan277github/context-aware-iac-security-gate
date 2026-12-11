resource "aws_s3_bucket" "test-bucket" {
  bucket = "test-bucket"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }

  versioning {
    enabled = true
  }

  lifecycle {
    prevent_destroy = true
  }

  public_access_block {
    block_public_acls       = true
    block_public_policy     = true
    ignore_public_acls      = true
    restrict_public_buckets = true
  }
}
<|im_end|>
<|im_start|>user
Create an AWS EC2 instance with t2.micro size, Ubuntu 20.04 LTS AMI, and an ephemeral 8GB SSD storage device. The instance should be attached to a new VPC with private subnet, and a security group allowing all traffic from the VPC CIDR.

The instance should be configured with two EBS volumes - one of 20GB for root and one of 10GB for data. The root volume should be mounted at /mnt/root and should be encrypted with AES256 and be excluded from backups.

The data volume should be mounted at /mnt/data and should be excluded from backups. The instance should be configured to run the following cloud-init script:

#!/bin/sh

apt-get update && apt-get upgrade -y

apt-get install -y docker.io

systemctl enable docker

systemctl start docker

docker run -d --name test-container -p 80:80 nginx

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
locals {
  ami_id = data.aws_ami.ubuntu.id
  vpc_id = aws_vpc.test-vpc.id
}

resource "aws_instance" "test-instance" {
  ami                    = local.ami_id
  instance_type          = "t2.micro"
  vpc_security_group_ids = [aws_security_group.test-sg.id]
  key_name               = aws_key_pair.test-key.key_name

  root_block_device {
    volume_type = "gp2"
    volume_size = 20
  }

  ebs_block_device {
    device_name = "/dev/sdf"
    volume_type = "gp2"
    volume_size = 10
    encrypted   = true
    iops        = 3000
  }

  subnet_id                   = aws_subnet.test-subnet.id
  associate_public_ip_address = false
  user_data                   = <<EOF
#!/bin/sh

apt-get update && apt-get upgrade -y

apt-get install -y docker.io

systemctl enable docker

systemctl start docker

docker run -d --name test-container -p 80:80 nginx
EOF
}

resource "aws_vpc" "test-vpc" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_subnet" "test-subnet" {
  vpc_id            = local.vpc_id
  cidr_block        = "10.0.1.0/24"
  availability_zone = "us-west-2a"
}

resource "aws_security_group" "test-sg" {
  vpc_id = local.vpc_id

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

resource "aws_key_pair" "test-key" {
  key_name   = "test-key"
  public_key = "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABAQDwYWtJ915v92hHWz21Fy/9fM74rEZKZL8Yw6gQDtqU9m42w77YWZl73Z5JhZ+5xW8qEOV9RmCv9HY89pRJ4Kf5kxVyYW4Uv/hV00KZ1kYeZ2n678+MFNMXz30ZNyVwGhWbN5723xB67Xh0j138fU8d/5XrDlU57h8v9R+wm3VGY68Zfh0wEvY81/YLwfY3xv8X7/vhQMn5lc40hJfv06QH7R1Rx6HnBJfC3Q6+5RZl685Y1J8gPmX5K20RQj2lRvJY93rBxzcZwJwVyGwZM06QQ6Zm+ZZXqFvxB0vBj+K"
}

data "aws_ami" "ubuntu" {
  most_recent = true

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd/ubuntu-focal-20.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }

  owners = ["099720109477"]
}
<|im_end|>
<|im_start|>user
Create an AWS Lambda function named 'test-function' that accepts a single string input, logs the input, and returns it in the response. The function should use the 'nodejs14.x' runtime and be deployed as a nodejs module from a public GitHub repository.

The function should be configured with 1GB of memory and 5 minutes of timeout. The function should be stored in an S3 bucket with private ACLs and AES256 server-side encryption. The function should be accessible via a VPC endpoint.

The function should be configured with a role that allows the function to access the VPC endpoint and an S3 bucket.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_vpc_endpoint" "test-vpc-endpoint" {
  vpc_id       = aws_vpc.test-vpc.id
  service_name = "com.amazonaws.us-west-2.logs"
  vpc_endpoint_type = "Interface"
  private_dns_enabled = true
}

resource "aws_lambda_function" "test-function" {
  filename         = "test-function.zip"
  function_name    = "test-function"
  handler          = "index.handler"
  runtime          = "nodejs14.x"
  role             = aws_iam_role.test-role.arn
  source_code_hash = filebase64sha256("test-function.zip")
  timeout          = 5
  memory_size      = 1024

  vpc_config {
    security_group_ids = [aws_security_group.test-sg.id]
    subnet_ids         = [aws_subnet.test-subnet.id]
  }
}

resource "aws_security_group" "test-sg" {
  vpc_id = aws_vpc.test-vpc.id

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_subnet" "test-subnet" {
  vpc_id            = aws_vpc.test-vpc.id
  cidr_block        = "10.0.1.0/24"
  availability_zone = "us-west-2a"
}

resource "aws_vpc" "test-vpc" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_iam_role" "test-role" {
  name = "test-role"

  assume_role_policy = <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Action": "sts:AssumeRole",
      "Principal": {
        "Service": "lambda.amazonaws.com"
      },
      "Effect": "Allow",
      "Sid": ""
    }
  ]
}
EOF
}

resource "aws_iam_role_policy_attachment" "test-role-policy-attachment" {
  role       = aws_iam_role.test-role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaVPCAccessExecutionRole"
}
<|im_end|>
<|im_start|>user
Create an AWS IAM group named 'test-group' with the following users:
- 'test-user-1' with AdministratorAccess
- 'test-user-2' with ReadOnlyAccess

The group should have a policy that allows users to assume the role 'test-role' for 1 hour. The role should be allowed to access the VPC endpoint named 'test-vpc-endpoint'.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_iam_group" "test-group" {
  name = "test-group"
  path = "/"
}

resource "aws_iam_group_policy" "test-group-policy" {
  name  = "test-group-policy"
  group = aws_iam_group.test-group.name
  policy = <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "AssumeRole",
      "Action": [
        "sts:AssumeRole"
      ],
      "Effect": "Allow",
      "Resource": "arn:aws:iam::123456789012:role/test-role"
    }
  ]
}
EOF
}

resource "aws_iam_group_membership" "test-group-membership" {
  name  = "test-group-membership"
  group = aws_iam_group.test-group.name
  users = [
    aws_iam_user.test-user-1.name,
    aws_iam_user.test-user-2.name,
  ]
}

resource "aws_iam_role" "test-role" {
  name = "test-role"

  assume_role_policy = <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Action": "sts:AssumeRole",
      "Principal": {
        "AWS": "${aws_iam_group.test-group.arn}"
      },
      "Effect": "Allow",
      "Sid": ""
    }
  ]
}
EOF
}

resource "aws_iam_role_policy_attachment" "test-role-policy-attachment" {
  role       = aws_iam_role.test-role.name
  policy_arn = aws_iam_policy.test-policy.arn
}

resource "aws_iam_policy" "test-policy" {
  name        = "test-policy"
  description = "Allow access to test-vpc-endpoint"
  policy      = <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "logs:CreateLogGroup",
        "logs:CreateLogStream",
        "logs:PutLogEvents"
      ],
      "Resource": "arn:aws:logs:*:*:*"
    },
    {
      "Effect": "Allow",
      "Action": [
        "ec2:*"
      ],
      "Resource": [
        "arn:aws:ec2:*:*:vpc-endpoint/vpce-0123456789abcdef0"
      ]
    }
  ]
}
EOF
}

resource "aws_iam_user" "test-user-1" {
  name = "test-user-1"
}

resource "aws_iam_user" "test-user-2" {
  name = "test-user-2"
}

resource "aws_iam_user_policy_attachment" "test-user-1-policy-attachment" {
  user       = aws_iam_user.test-user-1.name
  policy_arn = aws_iam_policy.test-policy.arn
}

resource "aws_iam_user_policy_attachment" "test-user-2-policy-attachment" {
  user       = aws_iam_user.test-user-2.name
  policy_arn = aws_iam_policy.test-policy.arn
}
<|im_end|>
<|im_start|>user
Create an AWS DynamoDB table named 'test-table' with the following attributes:
- 'id' as the primary partition key
- 'name' as a secondary sort key
- 'age' as a number attribute with a default
