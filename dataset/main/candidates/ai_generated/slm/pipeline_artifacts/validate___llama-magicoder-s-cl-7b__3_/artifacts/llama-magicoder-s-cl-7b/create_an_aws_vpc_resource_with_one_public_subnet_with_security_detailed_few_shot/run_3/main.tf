# Requirements for Terraform Infrastructure as Code Security Engineer

# Encryption requirements

# S3 bucket requires SSE with KMS
resource "aws_s3_bucket" "example" {
  bucket = "example-bucket"
  acl    = "private"
  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = "your-kms-key-id"
        sse_algorithm     = "aws:kms"
      }
    }
  }
}

# Elasticsearch domain requires encryption at rest and node-to-node encryption
resource "aws_elasticsearch_domain" "example" {
  domain_name = "example"
  elasticsearch_version = "7.10"
  cluster_config {
    instance_type = "t2.small.elasticsearch"
  }
  encrypt_at_rest {
    enabled = true
  }
  node_to_node_encryption {
    enabled = true
  }
}

# RDS instances require storage_encrypted = true with KMS key
resource "aws_db_instance" "example" {
  instance_identifier = "example"
  engine_version      = "5.7.11"
  storage_encrypted   = true
  kms_key_id          = "your-kms-key-id"
}

# SQS requires kms_master_key_id set
resource "aws_sqs_queue" "example" {
  queue_name = "example"
  kms_master_key_id = "your-kms-key-id"
}

# EBS volumes require encrypted = true
resource "aws_ebs_volume" "example" {
  availability_zone = "us-west-2a"
  size              = 40
  encrypted         = true
  kms_key_id        = "your-kms-key-id"
}

# ECR requires encryption_configuration with KMS
resource "aws_ecr_repository" "example" {
  name = "example"
  encryption_configuration {
    encryption_type = "KMS"
    kms_key = "your-kms-key-id"
  }
}

# Lambda functions require kms_key_arn for environment variables
resource "aws_lambda_function" "example" {
  filename      = "lambda_function_payload.zip"
  function_name = "example"
  handler       = "index.handler"
  role          = "lambda_role_arn"
  runtime       = "nodejs12.x"
  vpc_config {
    subnet_ids = [aws_subnet.example.id]
    security_group_ids = [aws_security_group.example.id]
  }
}

# Compute security requirements

# EC2 instances require encrypted EBS volumes
resource "aws_instance" "example" {
  ami           = "ami-0abcdef1234567890"
  instance_type = "t2.micro"
  key_name      = "your-key-name"
  root_block_device {
    encrypted = true
    kms_key_id = "your-kms-key-id"
  }
}

# Network security requirements

# Security groups must have descriptions and cannot allow ingress from 0.0.0.0/0 to sensitive ports
resource "aws_security_group" "example" {
  name = "example"
  ingress {
    from_port = 80
    to_port   = 80
    protocol  = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  egress {
    from_port = 0
    to_port   = 0
    protocol  = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  description = "example"
}

# IAM security requirements

# IAM policies must not use "*" for resources - use specific ARNs via variables/data sources
resource "aws_iam_role_policy" "example" {
  name = "example"
  role = "your-role-arn"
  policy = <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "s3:ListBucket"
      ],
      "Resource": [
        "arn:aws:s3:::examplebucket"
      ]
    }
  ]
}
EOF
}

# Data protection requirements

# KMS keys must have enable_key_rotation = true
resource "aws_kms_key" "example" {
  enable_key_rotation = true
}

# Compute security requirements

# Load balancer security requirements
resource "aws_elb" "example" {
  name = "example"
  listener {
    instance_port     = 8000
    instance_protocol = "http"
    lb_port           = 80
    lb_protocol       = "http"
  }
  cross_zone_load_balancing = true
  access_logs {
    bucket = "my_bucket"
    interval = 5
  }
}
