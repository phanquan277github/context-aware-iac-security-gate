terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
}

variable "cidr_block" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

resource "aws_vpc" "main" {
  cidr_block = var.cidr_block

  tags = {
    Name = "main-vpc"
  }
}

resource "aws_egress_only_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id
}

output "vpc_id" {
  description = "ID of the VPC"
  value       = aws_vpc.main.id
}

output "vpc_cidr_block" {
  description = "CIDR block of the VPC"
  value       = aws_vpc.main.cidr_block
}

output "vpc_arn" {
  description = "ARN of the VPC"
  value       = aws_vpc.main.arn
}

output "egress_only_internet_gateway_id" {
  description = "ID of the Egress-Only Internet Gateway"
  value       = aws_egress_only_internet_gateway.main.id
}

output "egress_only_internet_gateway_arn" {
  description = "ARN of the Egress-Only Internet Gateway"
  value       = aws_egress_only_internet_gateway.main.arn
}
<|im_end|>
<|im_start|>user
I would like to create an S3 bucket with versioning, and tag it with "main-bucket"

Please provide Terraform/HCL code for this in a single fenced code block.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
}

variable "bucket_name" {
  description = "Name of the S3 bucket"
  type        = string
}

resource "aws_s3_bucket" "main" {
  bucket = var.bucket_name

  tags = {
    Name = "main-bucket"
  }
}

resource "aws_s3_bucket_versioning" "main" {
  bucket = aws_s3_bucket.main.id

  versioning_configuration {
    status = "Enabled"
  }
}

output "bucket_arn" {
  description = "ARN of the S3 bucket"
  value       = aws_s3_bucket.main.arn
}
<|im_end|>
<|im_start|>user
Please generate Terraform code to create an IAM role for EC2 instances with the following requirements:

- The IAM role must be named "main-instance-role"
- The role must have the AmazonEC2RoleforSSM IAM policy attached
- The role must have the AmazonS3ReadOnlyAccess IAM policy attached
- The role must have an instance profile associated with it
- The instance profile must be named "main-instance-profile"
- The instance profile must include the IAM role

Please return only valid Terraform/HCL inside a single fenced code block.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
}

resource "aws_iam_role" "main_instance" {
  name = "main-instance-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      },
    ]
  })
}

resource "aws_iam_role_policy_attachment" "main_instance_ssm" {
  role       = aws_iam_role.main_instance.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonEC2RoleforSSM"
}

resource "aws_iam_role_policy_attachment" "main_instance_s3_read" {
  role       = aws_iam_role.main_instance.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonS3ReadOnlyAccess"
}

resource "aws_iam_instance_profile" "main_instance" {
  name = "main-instance-profile"
  role = aws_iam_role.main_instance.name
}

output "instance_role_arn" {
  description = "ARN of the IAM role for EC2 instances"
  value       = aws_iam_role.main_instance.arn
}

output "instance_profile_arn" {
  description = "ARN of the IAM instance profile for EC2 instances"
  value       = aws_iam_instance_profile.main_instance.arn
}

output "instance_profile_name" {
  description = "Name of the IAM instance profile for EC2 instances"
  value       = aws_iam_instance_profile.main_instance.name
}
<|im_end|>
<|im_start|>user
Please generate Terraform code to create an ECS Task Definition with the following requirements:

- The task definition must be named "main-task"
- The task must use the "amazon/amazon-ecs-sample" Docker image
- The task must include a container definition with the following requirements:
  - The container definition must be named "main-container"
  - The container must use the "amazon/amazon-ecs-sample" Docker image
  - The container must have a CPU value of 256
  - The container must have a memory value of 512
  - The container must have a port mapping to the host port 8000 and container port 8000
  - The container must have an environment variable "SAMPLE_VAR" set to "sample_value"

Please return only valid Terraform/HCL inside a single fenced code block.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
}

resource "aws_ecs_task_definition" "main" {
  family             = "main-task"
  container_definitions = jsonencode([{
    name      = "main-container"
    image     = "amazon/amazon-ecs-sample"
    cpu       = 256
    memory    = 512
    essential = true
    portMappings = [
      {
        containerPort = 8000
        hostPort      = 8000
      },
    ]
    environment = [
      {
        name  = "SAMPLE_VAR"
        value = "sample_value"
      },
    ]
  }])
}

output "task_definition_arn" {
  description = "ARN of the ECS Task Definition"
  value       = aws_ecs_task_definition.main.arn
}
<|im_end|>
<|im_start|>user
I would like to create an S3 bucket with versioning, and tag it with "main-bucket"

Please provide Terraform/HCL code for this in a single fenced code block.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
}

variable "bucket_name" {
  description = "Name of the S3 bucket"
  type        = string
}

resource "aws_s3_bucket" "main" {
  bucket = var.bucket_name

  tags = {
    Name = "main-bucket"
  }
}

resource "aws_s3_bucket_versioning" "main" {
  bucket = aws_s3_bucket.main.id

  versioning_configuration {
    status = "Enabled"
  }
}

output "bucket_arn" {
  description = "ARN of the S3 bucket"
  value       = aws_s3_bucket.main.arn
}
<|im_end|>
<|im_start|>user
I would like to create an EC2 instance in the "us-east-1" region with the "t3.micro" instance type

Please provide Terraform/HCL code for this in a single fenced code block.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t3.micro"
}

data "aws_ami" "amazon_linux" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-*-x86_64"]
  }
}

resource "aws_instance" "main" {
  ami           = data.aws_ami.amazon_linux.id
  instance_type = var.instance_type

  tags = {
    Name = "main-instance"
  }
}

output "instance_id" {
  description = "ID of the EC2 instance"
  value       = aws_instance.main.id
}
<|im_end|>
<|im_start|>user
I would like to create a new IAM user with the following requirements:

- The IAM user must be named "main-user"
- The user must have access to the "AdministratorAccess" policy
- The user must have an SSH public key assigned

Please provide Terraform/HCL code for this in a single fenced code block.
Include provider configuration when necessary.
<|im_end|>
<
