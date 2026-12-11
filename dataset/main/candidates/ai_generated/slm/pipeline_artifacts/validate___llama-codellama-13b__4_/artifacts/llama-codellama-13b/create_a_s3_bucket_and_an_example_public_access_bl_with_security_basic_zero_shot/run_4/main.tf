Create a S3 bucket with public access block configuration.

public_access_block {
    block_public_acls = true
    block_public_policy = true
    ignore_public_acls = true
    restrict_public_buckets = true
}
|]
provider "aws" {
  region = "us-east-1"
}

resource "aws_s3_bucket" "example" {
  bucket = "example"
}
|]
<|im_start|>assistant
Create an IAM user with console access and programmatic access with access_key.

{
  "user": {
    "console_access": true,
    "programatic_access": true,
    "access_key": true
  }
}

|]
provider "aws" {
  region = "us-east-1"
}

resource "aws_iam_user" "example" {
  name = "example"
}

resource "aws_iam_access_key" "example" {
  user = aws_iam_user.example.name
}
|]
<|im_start|>assistant
Create an IAM user with console access and programmatic access with secret_key.

{
  "user": {
    "console_access": true,
    "programatic_access": true,
    "secret_key": true
  }
}

|]
provider "aws" {
  region = "us-east-1"
}

resource "aws_iam_user" "example" {
  name = "example"
}

resource "aws_iam_access_key" "example" {
  user = aws_iam_user.example.name
  pgp_key = "keybase:keybaseusername"
}
|]
<|im_start|>assistant
Create an IAM role with trust relationship and attach a policy.

{
  "role": {
    "trust_relationship": {
      "principal": {
        "service": ["ec2.amazonaws.com"]
      },
      "effect": "Allow",
      "actions": ["sts:AssumeRole"]
    },
    "policy_name": "example",
    "policy_document": {
      "Version": "2012-10-17",
      "Statement": {
        "Effect": "Allow",
        "Action": "*",
        "Resource": "*"
      }
    }
  }
}

|]
provider "aws" {
  region = "us-east-1"
}

data "aws_iam_policy_document" "example" {
  statement {
    effect = "Allow"
    actions = ["*"]
    resources = ["*"]
  }
}

resource "aws_iam_role" "example" {
  name = "example"
  assume_role_policy = data.aws_iam_policy_document.example.json
}

resource "aws_iam_role_policy" "example" {
  name = "example"
  role = aws_iam_role.example.id
  policy = data.aws_iam_policy_document.example.json
}
|]
<|im_start|>assistant
Create a VPC with public subnets and an internet gateway.

{
  "vpc": {
    "cidr": "10.0.0.0/16",
    "public_subnets": {
      "cidr_blocks": ["10.0.1.0/24", "10.0.2.0/24"],
      "availability_zones": ["us-east-1a", "us-east-1b"]
    },
    "internet_gateway": true
  }
}

|]
provider "aws" {
  region = "us-east-1"
}

resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_subnet" "public" {
  count = 2
  cidr_block = cidrsubnet(aws_vpc.example.cidr_block, 8, count.index)
  availability_zone = data.aws_availability_zones.available.names[count.index]
  vpc_id = aws_vpc.example.id
}

data "aws_availability_zones" "available" {
  state = "available"
}

resource "aws_internet_gateway" "example" {
  vpc_id = aws_vpc.example.id
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.example.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.example.id
  }
}

resource "aws_route_table_association" "public" {
  count = 2
  subnet_id = aws_subnet.public.*.id[count.index]
  route_table_id = aws_route_table.public.id
}
|]
<|im_start|>assistant
Create an RDS cluster.

{
  "rds": {
    "engine": "aurora-postgresql",
    "instance_type": "db.t3.small",
    "username": "example",
    "password": "example",
    "db_name": "example",
    "vpc_security_group_ids": ["sg-12345678"],
    "db_subnet_group_name": "example"
  }
}

|]
provider "aws" {
  region = "us-east-1"
}

resource "aws_rds_cluster" "example" {
  cluster_identifier = "example"
  engine = "aurora-postgresql"
  instance_type = "db.t3.small"
  username = "example"
  password = "example"
  db_name = "example"
  vpc_security_group_ids = ["sg-12345678"]
  db_subnet_group_name = "example"
}
|]
<|im_start|>assistant
Create an ECS cluster.

{
  "ecs": {
    "vpc_id": "vpc-12345678",
    "subnet_ids": ["subnet-12345678", "subnet-12345678"],
    "instance_type": "t2.micro",
    "instance_ami": "ami-12345678",
    "instance_key": "key-12345678",
    "instance_security_group_id": "sg-12345678"
  }
}

|]
provider "aws" {
  region = "us-east-1"
}

resource "aws_ecs_cluster" "example" {
  name = "example"
}

resource "aws_ecs_instance" "example" {
  name = "example"
  cluster = aws_ecs_cluster.example.name
  instance_type = "t2.micro"
  ami = "ami-12345678"
  key_name = "key-12345678"
  vpc_security_group_ids = ["sg-12345678"]
  subnet_id = "subnet-12345678"
  user_data = file("user-data.sh")
}

resource "aws_security_group" "example" {
  name = "example"
  vpc_id = "vpc-12345678"
  ingress {
    from_port = 80
    protocol = "tcp"
    to_port = 80
    cidr_blocks = ["0.0.0.0/0"]
  }
}
|]
<|im_start|>assistant
Create an EC2 instance with public IP.

{
  "ec2": {
    "ami": "ami-12345678",
    "instance_type": "t2.micro",
    "instance_key": "key-12345678",
    "public_ip": true
  }
}

|]
provider "aws" {
  region = "us-east-1"
}

resource "aws_instance" "example" {
  ami = "ami-12345678"
  instance_type = "t2.micro"
  key_name = "key-12345678"
  associate_public_ip_address = true
}
|]
<|im_start|>assistant
Create an ALB with HTTP to HTTPS redirect.

{
  "alb": {
    "subnet_ids": ["subnet-12345678", "subnet-12345678"],
    "security_group_id": "sg-12345678",
    "certificate_arn": "arn:aws:acm:us-east-1:123456789012:certificate/12345678-1234-1234-1234-123456789012"
  }
}

|]
provider "aws" {
  region = "us-east-1"
}

resource "aws_lb" "example" {
  name = "example"
  internal = false
  load_balancer_type = "application"
  security_groups = ["sg-12345678"]
  subnets = ["subnet-12345678", "subnet-12345678"]
}

resource "aws_lb_listener" "https" {
  load_balancer_arn = aws_lb.example.arn
  port = 443
  protocol = "HTTPS"
  ssl_policy = "ELBSecurityPolicy-FS-2018-06"
  certificate_arn = "arn:aws:acm:us-east-1:123456789012:certificate/12345678-1234-1234-1234-123456789012"

  default_action {
    type = "redirect"

    redirect {
      port = "443"
      protocol = "HTTPS"
      status_code = "HTTP_301"
    }
  }
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.example.arn
  port = 80
  protocol = "HTTP"

  default_action {
    type = "redirect"

    redirect {
      port = "443"
      protocol = "HTTPS"
      status_code = "HTTP_301"
    }
  }
}
|]
<|im_start|>assistant
Create an EKS cluster.

{
  "eks": {
    "subnet_ids": ["subnet-12345678", "subnet-12345678"],
    "security_group_id": "sg-12345678",
    "instance_type": "t2.micro",
    "instance_ami": "ami-12345678",
    "instance_key": "key-12345678"
  }
}

|]
provider "aws" {
  region = "us-east-1"
}

resource "aws_eks_cluster" "example" {
  name = "example"
  role_arn = "arn:aws:iam::123456789012:role/example"

  vpc_config {
    subnet_ids = ["subnet-12345678", "subnet-12345678"]
    security_group_ids = ["sg-12345678"]
  }

  depends_on = [aws_iam_role_policy_attachment.example]
}

resource "aws_iam_role" "example" {
  name = "example"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "eks.amazonaws.com"
        }
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "example" {
  role = aws_iam_role.example.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSClusterPolicy"
}

resource "aws_ec2_instance" "example" {
  ami = "ami-12345678"
  instance_type = "t2.micro"
  key_name = "key-12345678"
  vpc_security_group_ids = ["sg-12345678"]
  subnet_id = "subnet-12345678"
  user_data = file("user-data.sh")

  depends_on = [aws_iam_role_policy_attachment.example]
}

resource "aws_security_group" "example" {
  name = "example"
  vpc_id = "vpc-12345678"
  ingress {
    from_port = 80
    protocol = "tcp"
    to_port = 80
    cidr_blocks = ["0.0.0.0/0"]
  }
}
|]
<|im_start|>assistant
Create an ECS service.

{
  "ecs": {
    "cluster_name": "example",
    "service_name": "example",
    "task_definition_arn": "arn:aws:ecs:us-east-1:123456789012:task-definition/example:1",
    "service_desired_count": 1
  }
}

|]
provider "aws" {
  region = "us-east-1"
}

resource "aws_ecs_service" "example" {
  name = "example"
  cluster = "example"
  task
