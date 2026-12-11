provider "aws" {
  region  = "us-west-2"
  profile = "default"
}

resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_subnet" "example" {
  vpc_id     = aws_vpc.example.id
  cidr_block = "10.0.0.0/24"
}

resource "aws_network_acl" "example" {
  vpc_id     = aws_vpc.example.id
  subnet_id  = aws_subnet.example.id
}
<|im_end|>
<|im_start|>user
Apply IAM policies and security groups to the instances

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_instance" "example" {
  # ... other configuration ...

  iam_instance_profile = aws_iam_instance_profile.example.id

  vpc_security_group_ids = [aws_security_group.example.id]
}

resource "aws_security_group" "example" {
  # ... other configuration ...

  ingress {
    from_port = 80
    to_port   = 80
    protocol  = "tcp"
    # ... other configurations ...
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    # ... other configurations ...
  }
}
<|im_end|>
<|im_start|>user
Enable encryption at rest and in transit

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_ebs_volume" "example" {
  # ... other configurations ...

  kms_key_id = "your-kms-key-id"
}

resource "aws_db_instance" "example" {
  # ... other configurations ...

  storage_encrypted = true
}

resource "aws_s3_bucket" "example" {
  # ... other configurations ...

  bucket_encryption {
    # ... other configurations ...

    aws_kms_key_id = "your-kms-key-id"
  }
}

resource "aws_elasticache_cluster" "example" {
  # ... other configurations ...

  security_groups    = [aws_security_group.example.id]
  cluster_ssl_enabled = true
  transit_encryption_enabled = true
}
<|im_end|>
<|im_start|>user
Use VPC endpoints for secure access

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_vpc_endpoint" "example" {
  service_name = "com.amazonaws.vpce"
  vpc_id       = aws_vpc.example.id
}
<|im_end|>
<|im_start|>user
Apply least-privilege IAM policies

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_iam_role" "example" {
  name = "example"

  assume_role_policy = <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Action": "sts:AssumeRole",
      "Principal": {
        "Service": "ec2.amazonaws.com"
      },
      "Effect": "Allow"
    }
  ]
}
EOF

  inline_policy {
    name = "example"

    policy = <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Action": [
        "s3:PutObject"
      ],
      "Resource": [
        "arn:aws:s3:::example-bucket/*"
      ],
      "Effect": "Allow"
    }
  ]
}
EOF
}
<|im_end|>
<|im_start|>user
Apply meaningful resource names and consistent tagging

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"

  tags = {
    Name = "example-vpc"
  }
}

resource "aws_subnet" "example" {
  vpc_id     = aws_vpc.example.id
  cidr_block = "10.0.0.0/24"

  tags = {
    Name = "example-subnet"
  }
}

resource "aws_security_group" "example" {
  name = "example-sg"

  tags = {
    Name = "example-sg"
  }
}

resource "aws_instance" "example" {
  # ... other configurations ...

  tags = {
    Name = "example-instance"
  }
}
<|im_end|>
<|im_start|>user
Include required provider and terraform version constraints

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
terraform {
  required_version = ">= 0.12"
  required_providers {
    aws = {
      source  = "hashiCorp/aws"
      version = ">= 2.7"
    }
  }
}
<|im_end|>
<|im_start|>user
Apply Checkov and Trivy compliance scans

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
checkov = "Checkov"
trivy    = "Trivy"
<|im_end|>
