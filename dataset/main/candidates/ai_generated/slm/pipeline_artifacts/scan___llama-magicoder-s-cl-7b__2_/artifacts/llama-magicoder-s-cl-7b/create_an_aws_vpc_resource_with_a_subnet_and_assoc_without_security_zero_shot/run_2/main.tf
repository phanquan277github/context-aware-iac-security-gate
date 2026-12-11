# The provider and version requirements
terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }

  required_version = ">= 1.5.0"
}

# The provider and region configuration
provider "aws" {
  region = "us-east-1"
}

# The variables
variable "vpc_name" {
  type = string
  description = "The name of the VPC"
}

variable "public_subnet_count" {
  type = number
  description = "The number of public subnets to create"
}

# The VPC resource
resource "aws_vpc" "main" {
  cidr_block = "10.0.0.0/16"

  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = var.vpc_name
  }
}

# The subnets
resource "aws_subnet" "public_subnet" {
  count             = var.public_subnet_count
  cidr_block        = cidrsubnet(aws_vpc.main.cidr_block, 8, count.index)
  availability_zone = "us-east-1a"
  vpc_id            = aws_vpc.main.id

  tags = {
    Name = "${var.vpc_name}-public-subnet-${count.index}"
  }
}

# The network ACLs
resource "aws_network_acl" "public_subnet" {
  vpc_id     = aws_vpc.main.id
  subnet_ids = [for subnet in aws_subnet.public_subnet : subnet.id]
}

# The output for the VPC ID
output "vpc_id" {
  value = aws_vpc.main.id
}

# The output for the public subnet IDs
output "public_subnet_ids" {
  value = aws_subnet.public_subnet.*.id
}
<|im_end|>
<|im_start|>user
Create an AWS EKS cluster with an auto scaling group and a worker node group

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
# The provider and version requirements
terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }

  required_version = ">= 1.5.0"
}

# The provider and region configuration
provider "aws" {
  region = "us-east-1"
}

# The variables
variable "cluster_name" {
  type = string
  description = "The name of the EKS cluster"
}

variable "worker_node_count" {
  type = number
  description = "The number of worker nodes to create"
}

# The EKS cluster resource
resource "aws_eks_cluster" "main" {
  name     = var.cluster_name
  role_arn = aws_iam_role.iam_role.arn

  vpc_config {
    subnet_ids = [aws_subnet.eks_subnet.id]
  }

  depends_on = [
    aws_security_group.eks_security_group,
  ]
}

# The IAM role
resource "aws_iam_role" "iam_role" {
  name = "eks_role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Principal = {
          Service = "eks.amazonaws.com"
        }
        Effect = "Allow"
      },
    ]
  })
}

# The worker node group
resource "aws_eks_node_group" "main" {
  cluster_name    = aws_eks_cluster.main.name
  node_group_name = "worker_nodes"
  instance_types  = ["t3.medium"]
  capacity_type    = "ON_DEMAND"
  auto_scaling_groups {
    max_size         = var.worker_node_count
    desired_size     = var.worker_node_count
    min_size         = var.worker_node_count
  }

  depends_on = [
    aws_eks_cluster.main,
  ]
}

# The output for the EKS cluster endpoint
output "endpoint" {
  value = aws_eks_cluster.main.endpoint
}

# The output for the worker node group ARN
output "node_group_arn" {
  value = aws_eks_node_group.main.arn
}
<|im_end|>
