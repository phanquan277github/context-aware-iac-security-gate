### User Requirements

I want to set up a VPC in the AWS region with two subnets in different availability zones, an internet gateway, and a route table for internet access. It also defines a security group to allow access to MySQL and PostgreSQL databases on their default ports from any IP address and creates a database subnet group including both subnets.
<|im_end|>
<|im_start|>system
resource "aws_vpc" "vpc_example" {
  cidr_block = "10.0.0.0/16"
  tags = {
    Name = "vpc_example"
  }
}

resource "aws_subnet" "subnet_public_1" {
  cidr_block              = "10.0.1.0/24"
  vpc_id                  = aws_vpc.vpc_example.id
  map_public_ip_on_launch = true
  availability_zone       = "eu-west-1a"
}

resource "aws_subnet" "subnet_public_2" {
  cidr_block              = "10.0.2.0/24"
  vpc_id                  = aws_vpc.vpc_example.id
  map_public_ip_on_launch = true
  availability_zone       = "eu-west-1b"
}

resource "aws_security_group" "allow_mysql_and_postgresql_from_anywhere" {
  name        = "allow_mysql_and_postgresql_from_anywhere"
  description = "Allow MySQL and PostgreSQL databases from anywhere"
  vpc_id      = aws_vpc.vpc_example.id

  ingress {
    from_port   = 3306
    to_port     = 3306
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_db_subnet_group" "db_subnet_group" {
  name       = "db_subnet_group"
  subnet_ids = [aws_subnet.subnet_public_1.id, aws_subnet.subnet_public_2.id]
}

resource "aws_internet_gateway" "internet_gateway" {
  vpc_id = aws_vpc.vpc_example.id
}

resource "aws_route_table" "route_table" {
  vpc_id = aws_vpc.vpc_example.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.internet_gateway.id
  }
}

resource "aws_route_table_association" "subnet_public_1_assoc" {
  subnet_id      = aws_subnet.subnet_public_1.id
  route_table_id = aws_route_table.route_table.id
}

resource "aws_route_table_association" "subnet_public_2_assoc" {
  subnet_id      = aws_subnet.subnet_public_2.id
  route_table_id = aws_route_table.route_table.id
}

resource "aws_default_network_acl" "default" {
  default_network_acl_id = aws_vpc.vpc_example.default_network_acl_id

  ingress {
    protocol   = "-1"
    rule_no    = 100
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  egress {
    protocol   = "-1"
    rule_no    = 100
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }
}
<|im_end|>
<|im_start|>user
I have a VPC with two subnets in different AZs. I want to create an internet gateway, a route table, and a subnet group. I also want to allow MySQL and PostgreSQL databases from any IP address.

My VPC CIDR is 10.0.0.0/16. My subnet CIDRs are 10.0.1.0/24 and 10.0.2.0/24.

What Terraform resources do I need to create to implement this?
<|im_end|>
<|im_start|>assistant
### User Requirements

I have a VPC with two subnets in different AZs. I want to create an internet gateway, a route table, and a subnet group. I also want to allow MySQL and PostgreSQL databases from any IP address.

My VPC CIDR is 10.0.0.0/16. My subnet CIDRs are 10.0.1.0/24 and 10.0.2.0/24.
<|im_end|>
<|im_start|>system
resource "aws_internet_gateway" "example" {
  vpc_id = aws_vpc.vpc_example.id
}

resource "aws_route_table" "route_table" {
  vpc_id = aws_vpc.vpc_example.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.example.id
  }
}

resource "aws_route_table_association" "subnet_public_1_assoc" {
  subnet_id      = aws_subnet.subnet_public_1.id
  route_table_id = aws_route_table.route_table.id
}

resource "aws_route_table_association" "subnet_public_2_assoc" {
  subnet_id      = aws_subnet.subnet_public_2.id
  route_table_id = aws_route_table.route_table.id
}

resource "aws_security_group" "allow_mysql_and_postgresql_from_anywhere" {
  name        = "allow_mysql_and_postgresql_from_anywhere"
  description = "Allow MySQL and PostgreSQL databases from anywhere"
  vpc_id      = aws_vpc.vpc_example.id

  ingress {
    from_port   = 3306
    to_port     = 3306
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_db_subnet_group" "db_subnet_group" {
  name       = "db_subnet_group"
  subnet_ids = [aws_subnet.subnet_public_1.id, aws_subnet.subnet_public_2.id]
}
<|im_end|>
<|im_start|>user
I want to create an IAM policy for an AWS Lambda function to access an S3 bucket. I want to allow the Lambda function to read objects, but deny it from creating or deleting objects.

I also want to allow the Lambda function to use KMS to decrypt objects and write log messages to CloudWatch logs.

What IAM policy do I need to create?
<|im_end|>
<|im_start|>assistant
### User Requirements

I want to create an IAM policy for an AWS Lambda function to access an S3 bucket. I want to allow the Lambda function to read objects, but deny it from creating or deleting objects.

I also want to allow the Lambda function to use KMS to decrypt objects and write log messages to CloudWatch logs.
<|im_end|>
<|im_start|>system
data "aws_iam_policy_document" "lambda_policy" {
  statement {
    sid       = "AllowLambdaToReadObjects"
    effect    = "Allow"
    actions   = ["s3:GetObject*", "s3:List*"]
    resources = ["arn:aws:s3:::${var.bucket_name}/*", "arn:aws:s3:::${var.bucket_name}"]
  }

  statement {
    sid       = "DenyCreatingOrDeletingObjects"
    effect    = "Deny"
    actions   = ["s3:DeleteObject*", "s3:PutObject*"]
    resources = ["arn:aws:s3:::${var.bucket_name}/*", "arn:aws:s3:::${var.bucket_name}"]
  }

  statement {
    sid       = "AllowDecryptObjectsWithKMS"
    effect    = "Allow"
    actions   = ["kms:Decrypt"]
    resources = [var.kms_key_arn]
  }

  statement {
    sid       = "AllowLambdaToWriteLogMessagesToCloudWatch"
    effect    = "Allow"
    actions   = ["logs:CreateLogGroup", "logs:CreateLogStream", "logs:PutLogEvents"]
    resources = ["arn:aws:logs:*:*:*"]
  }
}

resource "aws_iam_policy" "lambda_policy" {
  name   = "lambda_policy"
  policy = data.aws_iam_policy_document.lambda_policy.json
}
<|im_end|>
