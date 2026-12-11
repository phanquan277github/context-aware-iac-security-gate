Terraform provider configuration
<|im_end|>
<|im_start|>provider
provider "aws" {
  region  = "us-east-1"
}
<|im_end|>
<|im_start|>user
Create a VPC resource with the following attributes:
- CIDR block 10.0.0.0/16
- IPv6 enabled
- Tags
  - Environment: development
  - Name: my-vpc
<|im_end|>
<|im_start|>assistant

Terraform resource: aws_vpc
<|im_end|>
<|im_start|>provider
resource "aws_vpc" "development" {
  cidr_block             = "10.0.0.0/16"
  assign_generated_ipv6_cidr_block = true
  tags = {
    Name = "my-vpc"
    Environment = "development"
  }
}
<|im_end|>
<|im_start|>user
Create an AWS S3 resource with the following attributes:
- Bucket name "my-bucket"
- CIDR block 10.0.0.0/16
- IPv6 enabled
- Tags
  - Environment: development
  - Name: my-bucket
<|im_end|>
<|im_start|>assistant

Terraform resource: aws_s3_bucket
<|im_end|>
<|im_start|>provider
resource "aws_s3_bucket" "my-bucket" {
  bucket = "my-bucket"
  acl    = "private"
  force_destroy = true
  tags = {
    Name = "my-bucket"
    Environment = "development"
  }
}
<|im_end|>
<|im_start|>user
Create an AWS EC2 instance with the following attributes:
- VPC "my-vpc"
- Subnet "my-subnet"
- Instance type t2.micro
- Security group "my-sg"
- Tags
  - Environment: development
  - Name: my-instance
<|im_end|>
<|im_start|>assistant

Terraform resource: aws_instance
<|im_end|>
<|im_start|>provider
resource "aws_instance" "my-instance" {
  ami           = data.aws_ami.my-ami.id
  instance_type = "t2.micro"
  subnet_id = aws_subnet.my-subnet.id
  vpc_security_group_ids = [aws_security_group.my-sg.id]
  tags = {
    Name = "my-instance"
    Environment = "development"
  }
}
<|im_end|>
<|im_start|>user
Create an AWS security group with the following attributes:
- VPC "my-vpc"
- Ingress rule for port 22 from 10.0.0.0/16
- Egress rule for any port from 0.0.0.0/0
- Tags
  - Environment: development
  - Name: my-sg
<|im_end|>
<|im_start|>assistant

Terraform resource: aws_security_group
<|im_end|>
<|im_start|>provider
resource "aws_security_group" "my-sg" {
  name = "my-sg"
  description = "my-sg"
  vpc_id = aws_vpc.my-vpc.id
  ingress {
    cidr_blocks = ["10.0.0.0/16"]
    from_port = 22
    to_port = 22
    protocol = "tcp"
  }
  egress {
    cidr_blocks = ["0.0.0.0/0"]
    from_port = 0
    to_port = 0
    protocol = "-1"
  }
  tags = {
    Environment = "development"
    Name = "my-sg"
  }
}
<|im_end|>
<|im_start|>user
Create an AWS subnet with the following attributes:
- VPC "my-vpc"
- CIDR block 10.0.1.0/24
- IPv6 enabled
- Tags
  - Environment: development
  - Name: my-subnet
<|im_end|>
<|im_start|>assistant

Terraform resource: aws_subnet
<|im_end|>
<|im_start|>provider
resource "aws_subnet" "my-subnet" {
  cidr_block = "10.0.1.0/24"
  vpc_id = aws_vpc.my-vpc.id
  assign_ipv6_address_on_creation = true
  tags = {
    Name = "my-subnet"
    Environment = "development"
  }
}
<|im_end|>
<|im_start|>user
Create an AWS RDS instance with the following attributes:
- DB engine MySQL
- VPC "my-vpc"
- Subnet "my-subnet"
- DB instance class db.t2.micro
- DB name "my-db"
- Tags
  - Environment: development
  - Name: my-db
<|im_end|>
<|im_start|>assistant

Terraform resource: aws_db_instance
<|im_end|>
<|im_start|>provider
resource "aws_db_instance" "my-db" {
  identifier = "my-db"
  engine = "mysql"
  instance_class = "db.t2.micro"
  db_subnet_group_name = aws_db_subnet_group.my-db-subnet-group.name
  vpc_security_group_ids = [aws_security_group.my-sg.id]
  name = "my-db"
  tags = {
    Name = "my-db"
    Environment = "development"
  }
}
<|im_end|>
<|im_start|>user
Create an AWS DB subnet group with the following attributes:
- VPC "my-vpc"
- Subnets "my-subnet"
- Tags
  - Environment: development
  - Name: my-db-subnet-group
<|im_end|>
<|im_start|>assistant

Terraform resource: aws_db_subnet_group
<|im_end|>
<|im_start|>provider
resource "aws_db_subnet_group" "my-db-subnet-group" {
  name = "my-db-subnet-group"
  subnet_ids = [aws_subnet.my-subnet.id]
  tags = {
    Name = "my-db-subnet-group"
    Environment = "development"
  }
}
<|im_end|>
<|im_start|>user
Create an AWS ELB with the following attributes:
- VPC "my-vpc"
- Subnets "my-subnet"
- Security group "my-sg"
- Tags
  - Environment: development
  - Name: my-elb
<|im_end|>
<|im_start|>assistant

Terraform resource: aws_elb
<|im_end|>
<|im_start|>provider
resource "aws_elb" "my-elb" {
  name = "my-elb"
  subnets = [aws_subnet.my-subnet.id]
  security_groups = [aws_security_group.my-sg.id]
  tags = {
    Name = "my-elb"
    Environment = "development"
  }
}
<|im_end|>
<|im_start|>user
Create an AWS S3 bucket with the following attributes:
- Bucket name "my-bucket"
- CIDR block 10.0.0.0/16
- IPv6 enabled
- Tags
  - Environment: development
  - Name: my-bucket
<|im_end|>
<|im_start|>assistant

Terraform resource: aws_s3_bucket
<|im_end|>
<|im_start|>provider
resource "aws_s3_bucket" "my-bucket" {
  bucket = "my-bucket"
  acl    = "private"
  force_destroy = true
  tags = {
    Name = "my-bucket"
    Environment = "development"
  }
}
<|im_end|>
<|im_start|>user
Create an AWS IAM role with the following attributes:
- Trust policy allowing EC2 to assume role
- Policy allowing S3 read-only access
- Tags
  - Environment: development
  - Name: my-role
<|im_end|>
<|im_start|>assistant

Terraform resource: aws_iam_role
<|im_end|>
<|im_start|>provider
resource "aws_iam_role" "my-role" {
  name = "my-role"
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
  tags = {
    Name = "my-role"
    Environment = "development"
  }
}
<|im_end|>
<|im_start|>user
Create an AWS IAM instance profile with the following attributes:
- Name "my-instance-profile"
- Roles "my-role"
- Tags
  - Environment: development
  - Name: my-instance-profile
<|im_end|>
<|im_start|>assistant

Terraform resource: aws_iam_instance_profile
<|im_end|>
<|im_start|>provider
resource "aws_iam_instance_profile" "my-instance-profile" {
  name = "my-instance-profile"
  role = aws_iam_role.my-role.name
  tags = {
    Name = "my-instance-profile"
    Environment = "development"
  }
}
<|im_end|>
<|im_start|>user
Create an AWS IAM policy with the following attributes:
- Policy name "my-policy"
- Policy document allowing S3 read-only access
- Tags
  - Environment: development
  - Name: my-policy
<|im_end|>
<|im_start|>assistant

Terraform resource: aws_iam_policy
<|im_end|>
<|im_start|>provider
resource "aws_iam_policy" "my-policy" {
  name        = "my-policy"
  description = "my-policy"
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "s3:ListBucket",
          "s3:GetObject"
        ]
        Effect   = "Allow"
        Resource = aws_s3_bucket.my-bucket.arn
      }
    ]
  })
  tags = {
    Name = "my-policy"
    Environment = "development"
  }
}
<|im_end|>
<|im_start|>user
Create an AWS IAM user with the following attributes:
- User name "my-user"
- User policy "my-policy"
- Tags
  - Environment: development
  - Name: my-user
<|im_end|>
<|im_start|>assistant

Terraform resource: aws_iam_user
<|im_end|>
<|im_start|>provider
resource "aws_iam_user" "my-user" {
  name = "my-user"
  tags = {
    Name = "my-user"
    Environment = "development"
  }
}
<|im_end|>
<|im_start|>user
Create an AWS IAM access key with the following attributes:
- User "my-user"
- Status active
- Tags
  - Environment: development
  - Name: my-access-key
<|im_end|>
<|im_start|>assistant

Terraform resource: aws_iam_access_key
<|im_end|>
<|im_start|>provider
resource "aws_iam_access_key" "my-access-key" {
  user    = aws_iam_user.my-user.name
  status  = "Active"
  tags = {
    Name = "my-access-key"
    Environment = "development"
  }
}
<|im_end|>
<|im_start|>user
Create an AWS CloudWatch log group with the following attributes:
- Log group name "my-log-group"
- Retention in days 7
- Tags
  - Environment: development
  - Name: my-log-group
<|im_end|>
<|im_start|>assistant

Terraform resource: aws_cloudwatch_log_group
<|im_end|>
<|im_start|>provider
resource "aws_cloudwatch_log_group" "my-log-group" {
  name = "my-log-group"
  retention_in_days = 7
  tags = {
    Name = "my-log-group"
    Environment = "development"
  }
}
<|im_end|>
<|im_start|>user
Create an AWS KMS key with the following attributes:
- Key usage: "ENCRYPT_DECRYPT"
- Key spec: "SYMMETRIC_DEFAULT"
- Tags
  - Environment: development
  - Name: my-key
<|im_end|>
<|im_start|>assistant

Terraform resource: aws_kms_key
<|im_end|>
<|im_start|>provider
resource "aws_kms_key" "my-key" {
  key_usage = "ENCRYPT_DECRYPT"
  customer_master_key_spec = "SYMMETRIC_DEFAULT"
  description = "my-key"
  tags = {
    Name = "my-key"
    Environment = "development"
  }
}
<|im_end|>
<|im_start|>user
Create an AWS S3 bucket policy with the following attributes:
-
