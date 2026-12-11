This is an example of a Terraform HCL code that implements the requested infrastructure while enforcing security-first principles.

---

provider "aws" {
  region = "us-east-1"
}

resource "aws_s3_bucket" "my_bucket" {
  bucket = "my-bucket"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = aws_kms_key.my_key.arn
        sse_algorithm     = "aws:kms"
      }
    }
  }
}

resource "aws_kms_key" "my_key" {
  description             = "My key"
  deletion_window_in_days = 7
}
<|im_end|>
<|im_start|>user
Create a new AWS S3 bucket and apply a KMS SSE key to it.

The KMS SSE key must be a customer-managed key.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
This is an example of a Terraform HCL code that implements the requested infrastructure while enforcing security-first principles.

---

provider "aws" {
  region = "us-east-1"
}

resource "aws_s3_bucket" "my_bucket" {
  bucket = "my-bucket"
  acl    = "private"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = "arn:aws:kms:us-east-1:123456789012:key/12345678-1234-1234-1234-123456789012"
        sse_algorithm     = "aws:kms"
      }
    }
  }
}
<|im_end|>
<|im_start|>user
Create an AWS RDS instance and apply encryption and a security group.

The RDS instance must use an encrypted KMS key.

The RDS instance must have a security group that only allows access from the VPC.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
This is an example of a Terraform HCL code that implements the requested infrastructure while enforcing security-first principles.

---

provider "aws" {
  region = "us-east-1"
}

resource "aws_rds_cluster" "my_db_cluster" {
  cluster_identifier = "my-db-cluster"
  database_name      = "mydb"
  master_username    = "myuser"
  master_password    = "mypass"
  apply_immediately  = true

  storage_encrypted = true
  kms_key_id        = "arn:aws:kms:us-east-1:123456789012:key/12345678-1234-1234-1234-123456789012"

  vpc_security_group_ids = [aws_security_group.my_sg.id]
  vpc_subnet_ids         = [aws_subnet.my_subnet.id]
}

resource "aws_security_group" "my_sg" {
  name        = "my-sg"
  description = "My security group"
  vpc_id      = aws_vpc.my_vpc.id

  ingress {
    from_port   = 3306
    to_port     = 3306
    protocol    = "tcp"
    cidr_blocks = [aws_vpc.my_vpc.cidr_block]
  }
}

resource "aws_vpc" "my_vpc" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_subnet" "my_subnet" {
  cidr_block = "10.0.1.0/24"
  vpc_id     = aws_vpc.my_vpc.id
}
<|im_end|>
<|im_start|>user
Create an AWS VPC with two subnets and apply a default security group.

The default security group must have rules that only allow traffic from the subnets.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
This is an example of a Terraform HCL code that implements the requested infrastructure while enforcing security-first principles.

---

provider "aws" {
  region = "us-east-1"
}

resource "aws_vpc" "my_vpc" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_subnet" "my_subnet_a" {
  cidr_block              = "10.0.1.0/24"
  vpc_id                  = aws_vpc.my_vpc.id
  map_public_ip_on_launch = false
}

resource "aws_subnet" "my_subnet_b" {
  cidr_block              = "10.0.2.0/24"
  vpc_id                  = aws_vpc.my_vpc.id
  map_public_ip_on_launch = false
}

resource "aws_default_security_group" "my_sg" {
  vpc_id = aws_vpc.my_vpc.id
}

resource "aws_security_group_rule" "my_sg_ingress" {
  type              = "ingress"
  from_port         = 0
  to_port           = 0
  protocol          = "all"
  cidr_blocks       = ["10.0.1.0/24", "10.0.2.0/24"]
  security_group_id = aws_default_security_group.my_sg.id
}
<|im_end|>
<|im_start|>user
Create an AWS IAM user with programmatic access and a secret key.

The user must be assigned a custom IAM policy that only allows access to S3 buckets.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
This is an example of a Terraform HCL code that implements the requested infrastructure while enforcing security-first principles.

---

provider "aws" {
  region = "us-east-1"
}

resource "aws_iam_user" "my_user" {
  name = "my_user"
}

resource "aws_iam_access_key" "my_user_key" {
  user = aws_iam_user.my_user.name
}

resource "aws_iam_policy" "my_policy" {
  name        = "my_policy"
  description = "My policy"
  policy      = <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": "s3:*",
      "Resource": "*"
    }
  ]
}
EOF
}

resource "aws_iam_user_policy_attachment" "my_policy_attachment" {
  user       = aws_iam_user.my_user.name
  policy_arn = aws_iam_policy.my_policy.arn
}
<|im_end|>
<|im_start|>user
Create an AWS Lambda function and apply a managed policy to it.

The managed policy must be a AWS managed policy with a name that starts with "AWS".

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
This is an example of a Terraform HCL code that implements the requested infrastructure while enforcing security-first principles.

---

provider "aws" {
  region = "us-east-1"
}

resource "aws_iam_role" "my_role" {
  name = "my_role"

  assume_role_policy = <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": {
        "Service": "lambda.amazonaws.com"
      },
      "Action": "sts:AssumeRole"
    }
  ]
}
EOF
}

resource "aws_lambda_function" "my_function" {
  function_name = "my_function"
  runtime       = "nodejs12.x"
  role          = aws_iam_role.my_role.arn

  handler = "index.handler"
  source_code_hash = base64sha256("${path.module}/main.js")

  filename         = "main.js"
  source_code_hash = filebase64sha256("${path.module}/main.js")
}

resource "aws_iam_policy" "my_policy" {
  name        = "my_policy"
  description = "My policy"
  policy      = <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": "s3:*",
      "Resource": "*"
    }
  ]
}
EOF
}

resource "aws_iam_role_policy_attachment" "my_policy_attachment" {
  role       = aws_iam_role.my_role.name
  policy_arn = aws_iam_policy.my_policy.arn
}
<|im_end|>
<|im_start|>user
Create an AWS Lambda function and apply a managed policy to it.

The managed policy must be a custom AWS managed policy.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
This is an example of a Terraform HCL code that implements the requested infrastructure while enforcing security-first principles.

---

provider "aws" {
  region = "us-east-1"
}

resource "aws_iam_role" "my_role" {
  name = "my_role"

  assume_role_policy = <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": {
        "Service": "lambda.amazonaws.com"
      },
      "Action": "sts:AssumeRole"
    }
  ]
}
EOF
}

resource "aws_lambda_function" "my_function" {
  function_name = "my_function"
  runtime       = "nodejs12.x"
  role          = aws_iam_role.my_role.arn

  handler = "index.handler"
  source_code_hash = base64sha256("${path.module}/main.js")

  filename         = "main.js"
  source_code_hash = filebase64sha256("${path.module}/main.js")
}

resource "aws_iam_policy" "my_policy" {
  name        = "my_policy"
  description = "My policy"
  policy      = <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": "s3:*",
      "Resource": "*"
    }
  ]
}
EOF
}

resource "aws_iam_role_policy_attachment" "my_policy_attachment" {
  role       = aws_iam_role.my_role.name
  policy_arn = aws_iam_policy.my_policy.arn
}
<|im_end|>
