<|im_end|>
<|im_start|>user
<|im_end|>
<|im_start|>assistant
<|im_end|>
<|im_start|>system
provider "aws" {
  region = var.aws_region
}

locals {
  s3_bucket_name_1 = "s3-bucket-1"
  s3_bucket_name_2 = "s3-bucket-2"
}

variable "aws_region" {
  description = "AWS region"
  type        = string
}

resource "aws_s3_bucket" "this" {
  bucket = local.s3_bucket_name_1
  acl    = "private"

  logging {
    target_bucket = aws_s3_bucket.logging.id
    target_prefix = "log/"
  }
}

resource "aws_s3_bucket" "logging" {
  bucket = local.s3_bucket_name_2
  acl    = "private"
}

output "s3_bucket_1_arn" {
  value = aws_s3_bucket.this.arn
}

output "s3_bucket_1_domain_name" {
  value = aws_s3_bucket.this.bucket_domain_name
}

output "s3_bucket_1_id" {
  value = aws_s3_bucket.this.id
}

output "s3_bucket_2_arn" {
  value = aws_s3_bucket.logging.arn
}

output "s3_bucket_2_domain_name" {
  value = aws_s3_bucket.logging.bucket_domain_name
}

output "s3_bucket_2_id" {
  value = aws_s3_bucket.logging.id
}
<|im_end|>
<|im_start|>user
Create an S3 bucket, an IAM role, and an EC2 instance. Ensure that the EC2 instance is able to access the S3 bucket and the IAM role has permission to access the instance.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
<|im_end|>
<|im_start|>user
<|im_end|>
<|im_start|>assistant
<|im_end|>
<|im_start|>system
provider "aws" {
  region = var.aws_region
}

variable "aws_region" {
  description = "AWS region"
  type        = string
}

resource "aws_s3_bucket" "this" {
  bucket = "s3-bucket"
  acl    = "private"
}

resource "aws_iam_role" "this" {
  name = "iam-role"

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

resource "aws_iam_instance_profile" "this" {
  name = "iam-instance-profile"
  role = aws_iam_role.this.name
}

resource "aws_iam_role_policy" "this" {
  name   = "iam-role-policy"
  role   = aws_iam_role.this.id
  policy = data.aws_iam_policy_document.this.json
}

data "aws_iam_policy_document" "this" {
  statement {
    effect = "Allow"
    actions = [
      "s3:Get*",
      "s3:List*"
    ]
    resources = [aws_s3_bucket.this.arn]
  }
}

resource "aws_instance" "this" {
  ami           = "ami-056b473e7e631cacf" # Ubuntu 18.04 LTS
  instance_type = "t3.nano"

  iam_instance_profile = aws_iam_instance_profile.this.name

  vpc_security_group_ids = [aws_security_group.this.id]
  subnet_id              = aws_subnet.this.id

  tags = {
    Name = "ec2"
  }
}

resource "aws_security_group" "this" {
  name        = "sg-ec2"
  description = "Security group for EC2"
  vpc_id      = aws_vpc.this.id
}

resource "aws_security_group_rule" "ec2_ingress" {
  type              = "ingress"
  from_port         = 0
  to_port           = 0
  protocol          = -1
  cidr_blocks       = ["0.0.0.0/0"]
  security_group_id = aws_security_group.this.id
}

resource "aws_security_group_rule" "ec2_egress" {
  type              = "egress"
  from_port         = 0
  to_port           = 0
  protocol          = -1
  cidr_blocks       = ["0.0.0.0/0"]
  security_group_id = aws_security_group.this.id
}

resource "aws_vpc" "this" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_subnet" "this" {
  cidr_block = cidrsubnet(aws_vpc.this.cidr_block, 2, 0)
  vpc_id     = aws_vpc.this.id
}

resource "aws_route_table" "this" {
  vpc_id = aws_vpc.this.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.this.id
  }
}

resource "aws_route_table_association" "this" {
  subnet_id      = aws_subnet.this.id
  route_table_id = aws_route_table.this.id
}

resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id
}

output "s3_bucket_arn" {
  value = aws_s3_bucket.this.arn
}

output "s3_bucket_domain_name" {
  value = aws_s3_bucket.this.bucket_domain_name
}

output "s3_bucket_id" {
  value = aws_s3_bucket.this.id
}

output "iam_role_arn" {
  value = aws_iam_role.this.arn
}

output "iam_role_id" {
  value = aws_iam_role.this.id
}

output "iam_role_name" {
  value = aws_iam_role.this.name
}

output "ec2_instance_id" {
  value = aws_instance.this.id
}

output "ec2_instance_arn" {
  value = aws_instance.this.arn
}

output "ec2_instance_private_ip" {
  value = aws_instance.this.private_ip
}

output "ec2_instance_public_ip" {
  value = aws_instance.this.public_ip
}
<|im_end|>
<|im_start|>user
Create a VPC, an EC2 instance, and an RDS instance. Ensure that the EC2 instance is able to access the RDS instance.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
<|im_end|>
<|im_start|>user
<|im_end|>
<|im_start|>assistant
<|im_end|>
<|im_start|>system
provider "aws" {
  region = var.aws_region
}

variable "aws_region" {
  description = "AWS region"
  type        = string
}

resource "aws_vpc" "this" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_subnet" "public" {
  cidr_block = cidrsubnet(aws_vpc.this.cidr_block, 2, 0)
  vpc_id     = aws_vpc.this.id
}

resource "aws_subnet" "private" {
  cidr_block = cidrsubnet(aws_vpc.this.cidr_block, 2, 1)
  vpc_id     = aws_vpc.this.id
}

resource "aws_security_group" "this" {
  name        = "sg-ec2"
  description = "Security group for EC2"
  vpc_id      = aws_vpc.this.id
}

resource "aws_security_group_rule" "ec2_ingress" {
  type              = "ingress"
  from_port         = 0
  to_port           = 0
  protocol          = -1
  cidr_blocks       = ["0.0.0.0/0"]
  security_group_id = aws_security_group.this.id
}

resource "aws_security_group_rule" "ec2_egress" {
  type              = "egress"
  from_port         = 0
  to_port           = 0
  protocol          = -1
  cidr_blocks       = ["0.0.0.0/0"]
  security_group_id = aws_security_group.this.id
}

resource "aws_db_subnet_group" "this" {
  name       = "subnet-group"
  subnet_ids = [aws_subnet.private.id]
}

resource "aws_db_instance" "this" {
  allocated_storage    = 20
  max_allocated_storage = 100
  storage_type         = "gp2"
  engine               = "mysql"
  engine_version       = "5.7"
  instance_class       = "db.t2.micro"
  name                 = "db"
  username             = "user"
  password             = "password"
  skip_final_snapshot  = true
  db_subnet_group_name = aws_db_subnet_group.this.name
  vpc_security_group_ids = [aws_security_group.this.id]
}

resource "aws_instance" "this" {
  ami           = "ami-056b473e7e631cacf" # Ubuntu 18.04 LTS
  instance_type = "t3.nano"

  vpc_security_group_ids = [aws_security_group.this.id]
  subnet_id              = aws_subnet.public.id
}

resource "aws_route_table" "this" {
  vpc_id = aws_vpc.this.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.this.id
  }
}

resource "aws_route_table_association" "this" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.this.id
}

resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id
}

output "rds_instance_endpoint" {
  value = aws_db_instance.this.endpoint
}

output "ec2_instance_id" {
  value = aws_instance.this.id
}

output "ec2_instance_arn" {
  value = aws_instance.this.arn
}

output "ec2_instance_private_ip" {
  value = aws_instance.this.private_ip
}

output "ec2_instance_public_ip" {
  value = aws_instance.this.public_ip
}
<|im_end|>
<|im_start|>user
Create a VPC, an EC2 instance, and an RDS instance. Ensure that the EC2 instance is able to access the RDS instance using a DNS name.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
<|im_end|>
<|im_start|>user
<|im_end|>
<|im_start|>assistant
<|im_end|>
<|im_start|>system
provider "aws" {
  region = var.aws_region
}

variable "aws_region" {
  description = "AWS region"
  type        = string
}

resource "aws_vpc" "this" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_subnet" "public" {
  cidr_block = cidrsubnet(aws_vpc.this.cidr_block, 2, 0)
  vpc_id     = aws_vpc.this.id
}

resource "aws_subnet" "private" {
  cidr_block = cidrsubnet(aws_vpc.this.cidr_block, 2, 1)
  vpc_id     = aws_vpc.this.id
}

resource "aws_security_group" "this" {
  name        = "sg-ec2"
  description = "Security group for EC2"
  vpc_id      = aws_vpc.this.id
}

resource "aws_security_group_rule" "ec2_ingress" {
  type              = "ingress"
  from_port         = 0
  to_port           = 0
  protocol          = -1
