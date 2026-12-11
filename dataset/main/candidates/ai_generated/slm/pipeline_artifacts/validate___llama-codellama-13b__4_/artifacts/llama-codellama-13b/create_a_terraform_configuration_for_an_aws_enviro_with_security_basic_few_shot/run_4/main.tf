Please provide an example of Terraform configuration for the following infrastructure:

1. An AWS KMS key with the following details:
- Key description: "Key for encrypting sensitive data in AWS"
- Key deletion window in days: 10
2. An AWS S3 bucket with the following details:
- Bucket name: "my-data-bucket"
- Bucket encryption: enabled
- Server-side encryption (SSE) algorithm: AWS managed KMS
- SSE KMS master key: reference the KMS key from step 1

The encryption should use the KMS algorithm specified in AWS.
Include resource blocks for each component and ensure the bucket encryption references the KMS key's ARN and uses the KMS algorithm for encryption.

Note: You should only return the Terraform/HCL code for the configuration. Do not provide any comments or explanations.
<|im_end|>
<|im_start|>user
resource "aws_kms_key" "sensitive_data_key" {
  description = "Key for encrypting sensitive data in AWS"
  deletion_window_in_days = 10
}

resource "aws_s3_bucket" "data_bucket" {
  bucket = "my-data-bucket"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = aws_kms_key.sensitive_data_key.arn
        sse_algorithm     = "aws:kms"
      }
    }
  }
}
<|im_end|>
<|im_start|>assistant
Please provide an example of Terraform configuration for the following infrastructure:

1. An AWS IAM user with the following details:
- Username: "my-user"
- Path: "/"
- Group membership: reference the "administrators" group
- Password: "Pass@123"

The password must meet the AWS password policy.
Include a resource block for the user.

Note: You should only return the Terraform/HCL code for the configuration. Do not provide any comments or explanations.
<|im_end|>
<|im_start|>user
resource "aws_iam_user" "my_user" {
  name = "my-user"
  path = "/"

  password_policy {
    require_uppercase_characters = true
    require_lowercase_characters = true
    require_numbers              = true
    require_symbols              = true
    minimum_password_length      = 10
  }

  tags = {
    name = "my-user"
  }
}

resource "aws_iam_user_group_membership" "my_user_group_membership" {
  user = aws_iam_user.my_user.name

  groups = [
    "administrators",
  ]
}
<|im_end|>
<|im_start|>assistant
Please provide an example of Terraform configuration for the following infrastructure:

1. An AWS EC2 instance with the following details:
- Instance type: t2.micro
- VPC subnet: reference the "private" subnet
- Security group: reference the "my-sg" security group
- Key pair name: "my-key-pair"

The instance should have a private IP address and be tagged with the name "my-instance".
Include a resource block for the instance.

Note: You should only return the Terraform/HCL code for the configuration. Do not provide any comments or explanations.
<|im_end|>
<|im_start|>user
resource "aws_instance" "my_instance" {
  ami             = "ami-0c55b159cbfafe1f0"
  instance_type   = "t2.micro"
  subnet_id       = data.aws_subnet.private_subnet.id
  security_groups = [aws_security_group.my_sg.id]
  key_name        = "my-key-pair"

  associate_public_ip_address = false
  private_ip                  = "10.0.0.100"

  tags = {
    Name = "my-instance"
  }
}
<|im_end|>
<|im_start|>assistant
Please provide an example of Terraform configuration for the following infrastructure:

1. An AWS VPC with the following details:
- VPC CIDR block: 10.0.0.0/16
- Instance tenancy: dedicated
- Enable DNS hostnames and DNS support

The VPC should be tagged with the name "my-vpc".
Include a resource block for the VPC.

Note: You should only return the Terraform/HCL code for the configuration. Do not provide any comments or explanations.
<|im_end|>
<|im_start|>user
resource "aws_vpc" "my_vpc" {
  cidr_block           = "10.0.0.0/16"
  instance_tenancy     = "dedicated"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "my-vpc"
  }
}
<|im_end|>
<|im_start|>assistant
Please provide an example of Terraform configuration for the following infrastructure:

1. An AWS IAM role with the following details:
- Role name: "my-role"
- Assume role policy: reference the "ec2-assume-role-policy" policy
- Role policy: reference the "ec2-role-policy" policy

The role should be tagged with the name "my-role".
Include a resource block for the role.

Note: You should only return the Terraform/HCL code for the configuration. Do not provide any comments or explanations.
<|im_end|>
<|im_start|>user
resource "aws_iam_role" "my_role" {
  name = "my-role"

  assume_role_policy = data.aws_iam_policy_document.ec2-assume-role-policy.json
  inline_policy      = data.aws_iam_policy_document.ec2-role-policy.json

  tags = {
    Name = "my-role"
  }
}
<|im_end|>
<|im_start|>assistant
Please provide an example of Terraform configuration for the following infrastructure:

1. An AWS IAM policy document with the following details:
- Policy name: "my-policy"
- Policy document: reference the "my-policy-document.json" file

Include a data block for the policy.

Note: You should only return the Terraform/HCL code for the configuration. Do not provide any comments or explanations.
<|im_end|>
<|im_start|>user
data "aws_iam_policy_document" "my_policy" {
  source = "my-policy-document.json"
}
<|im_end|>
<|im_start|>assistant
Please provide an example of Terraform configuration for the following infrastructure:

1. An AWS S3 bucket with the following details:
- Bucket name: "my-data-bucket"
- Bucket encryption: enabled
- Server-side encryption (SSE) algorithm: AWS managed KMS

The bucket should be tagged with the name "my-data-bucket".
Include a resource block for the bucket.

Note: You should only return the Terraform/HCL code for the configuration. Do not provide any comments or explanations.
<|im_end|>
<|im_start|>user
resource "aws_s3_bucket" "data_bucket" {
  bucket = "my-data-bucket"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm     = "aws:kms"
      }
    }
  }
}
<|im_end|>
<|im_start|>assistant
Please provide an example of Terraform configuration for the following infrastructure:

1. An AWS RDS instance with the following details:
- DB instance class: db.t2.micro
- DB instance engine: MySQL
- DB instance name: "my-rds-instance"
- DB instance parameter group: reference the "rds-instance-param-group" parameter group
- DB instance subnet group: reference the "rds-instance-subnet-group" subnet group
- DB instance security group: reference the "rds-instance-sg" security group
- DB instance storage type: gp2
- DB instance multi-AZ deployment: true

The DB instance should be tagged with the name "my-rds-instance".
Include a resource block for the DB instance.

Note: You should only return the Terraform/HCL code for the configuration. Do not provide any comments or explanations.
<|im_end|>
<|im_start|>user
resource "aws_db_instance" "rds_instance" {
  allocated_storage    = 20
  storage_type         = "gp2"
  engine               = "mysql"
  instance_class       = "db.t2.micro"
  name                 = "my-rds-instance"
  username             = "my-username"
  password             = "Pass@123"
  multi_az             = true
  db_subnet_group_name = aws_db_subnet_group.rds-instance-subnet-group.name
  vpc_security_group_ids = [
    aws_security_group.rds-instance-sg.id
  ]
  parameter_group_name = aws_db_parameter_group.rds-instance-param-group.name
}
<|im_end|>
<|im_start|>assistant
Please provide an example of Terraform configuration for the following infrastructure:

1. An AWS VPC with the following details:
- VPC CIDR block: 10.0.0.0/16
- Instance tenancy: default
- Enable DNS hostnames and DNS support

The VPC should be tagged with the name "my-vpc".
Include a resource block for the VPC.

Note: You should only return the Terraform/HCL code for the configuration. Do not provide any comments or explanations.
<|im_end|>
<|im_start|>user
resource "aws_vpc" "my_vpc" {
  cidr_block           = "10.0.0.0/16"
  instance_tenancy     = "default"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "my-vpc"
  }
}
<|im_end|>
<|im_start|>assistant
Please provide an example of Terraform configuration for the following infrastructure:

1. An AWS IAM user with the following details:
- Username: "my-user"
- Path: "/"
- Group membership: reference the "administrators" group
- Access key and secret: generate access key and secret

The user should be tagged with the name "my-user".
Include a resource block for the user.

Note: You should only return the Terraform/HCL code for the configuration. Do not provide any comments or explanations.
<|im_end|>
<|im_start|>user
resource "aws_iam_user" "my_user" {
  name = "my-user"
  path = "/"

  tags = {
    Name = "my-user"
  }
}

resource "aws_iam_access_key" "my_user_access_key" {
  user = aws_iam_user.my_user.name
}

resource "aws_iam_user_group_membership" "my_user_group_membership" {
  user = aws_iam_user.my_user.name

  groups = [
    "administrators",
  ]
}
<|im_end|>
<|im_start|>assistant
Please provide an example of Terraform configuration for the following infrastructure:

1. An AWS S3 bucket with the following details:
- Bucket name: "my-data-bucket"
- Bucket encryption: enabled
- Server-side encryption (SSE) algorithm: AWS managed KMS
- SSE KMS master key
