AWS VPC resource with private subnets and network ACLs to control ingress and egress traffic

resource "aws_vpc" "default" {
  cidr_block = "10.0.0.0/16"
  tags = {
    Name = "example-vpc"
  }
}

resource "aws_subnet" "private_subnet_1" {
  vpc_id     = aws_vpc.default.id
  cidr_block = "10.0.1.0/24"
  tags = {
    Name = "private-subnet-1"
  }
}

resource "aws_subnet" "private_subnet_2" {
  vpc_id     = aws_vpc.default.id
  cidr_block = "10.0.2.0/24"
  tags = {
    Name = "private-subnet-2"
  }
}

resource "aws_network_acl" "private_subnet_1_inbound" {
  vpc_id     = aws_vpc.default.id
  subnet_ids = [aws_subnet.private_subnet_1.id]

  ingress {
    protocol   = -1
    rule_no    = 100
    action     = "allow"
    cidr_block = "10.0.1.0/24"
    from_port  = 0
    to_port    = 0
  }

  ingress {
    protocol   = -1
    rule_no    = 110
    action     = "allow"
    cidr_block = "10.0.2.0/24"
    from_port  = 0
    to_port    = 0
  }

  tags = {
    Name = "private-subnet-1-inbound"
  }
}

resource "aws_network_acl" "private_subnet_1_outbound" {
  vpc_id     = aws_vpc.default.id
  subnet_ids = [aws_subnet.private_subnet_1.id]

  egress {
    protocol   = -1
    rule_no    = 100
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  tags = {
    Name = "private-subnet-1-outbound"
  }
}

resource "aws_network_acl" "private_subnet_2_inbound" {
  vpc_id     = aws_vpc.default.id
  subnet_ids = [aws_subnet.private_subnet_2.id]

  ingress {
    protocol   = -1
    rule_no    = 100
    action     = "allow"
    cidr_block = "10.0.1.0/24"
    from_port  = 0
    to_port    = 0
  }

  ingress {
    protocol   = -1
    rule_no    = 110
    action     = "allow"
    cidr_block = "10.0.2.0/24"
    from_port  = 0
    to_port    = 0
  }

  tags = {
    Name = "private-subnet-2-inbound"
  }
}

resource "aws_network_acl" "private_subnet_2_outbound" {
  vpc_id     = aws_vpc.default.id
  subnet_ids = [aws_subnet.private_subnet_2.id]

  egress {
    protocol   = -1
    rule_no    = 100
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  tags = {
    Name = "private-subnet-2-outbound"
  }
}

provider "aws" {
  region = "us-east-1"
}
<|im_end|>
<|im_start|>user
Create an AWS ECS Fargate task definition with the following parameters:
- Task name: my-fargate-task
- Image URI: public.ecr.aws/docker/library/nginx:latest
- CPU: 512
- Memory: 1024
- Port mappings:
  - 8080:80
  - 8443:443
- Environment variables:
  - "HELLO_WORLD=hello-world"
- Secrets:
  - "my-secret" with value "secret"
- Log configuration:
  - Log group name: my-fargate-task-logs
  - Log stream name: my-fargate-task-logs/stream
- Network mode: awsvpc
- Requires compatibility with AWS Fargate
- Requires task IAM role

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
AWS ECS Fargate task definition resource with specified parameters

resource "aws_ecs_task_definition" "my-fargate-task" {
  family                   = "my-fargate-task"
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = 512
  memory                   = 1024
  execution_role_arn       = aws_iam_role.my-fargate-task-role.arn
  task_role_arn            = aws_iam_role.my-fargate-task-role.arn
  container_definitions    = jsonencode([{
    name      = "my-fargate-task"
    image     = "public.ecr.aws/docker/library/nginx:latest"
    cpu       = 512
    memory    = 1024
    essential = true
    portMappings = [{
      containerPort = 8080
      hostPort      = 8080
    }, {
      containerPort = 8443
      hostPort      = 8443
    }]
    environment = [{
      name  = "HELLO_WORLD"
      value = "hello-world"
    }]
    secrets = [{
      name      = "my-secret"
      valueFrom = "my-secret"
    }]
    logConfiguration = {
      logDriver = "awslogs"
      options = {
        awslogs-group         = aws_cloudwatch_log_group.my-fargate-task-logs.name
        awslogs-region        = aws_cloudwatch_log_group.my-fargate-task-logs.region
        awslogs-stream-prefix = "my-fargate-task-logs"
      }
    }
  }])
}

resource "aws_cloudwatch_log_group" "my-fargate-task-logs" {
  name              = "my-fargate-task-logs"
  retention_in_days = 30
}

resource "aws_iam_role" "my-fargate-task-role" {
  name               = "my-fargate-task-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = {
        Service = "ecs-tasks.amazonaws.com"
      }
    }]
  })
  path               = "/"
  force_detach_policies = true
}

provider "aws" {
  region = "us-east-1"
}
<|im_end|>
<|im_start|>user
Create an AWS S3 bucket with the following parameters:
- Name: my-s3-bucket
- Versioning enabled
- Logging enabled with logs stored in a bucket named my-s3-bucket-logs

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
AWS S3 bucket resource with specified parameters

resource "aws_s3_bucket" "my-s3-bucket" {
  bucket        = "my-s3-bucket"
  acl           = "private"
  force_destroy = true

  versioning {
    enabled = true
  }

  logging {
    target_bucket = aws_s3_bucket.my-s3-bucket-logs.id
    target_prefix = "log/"
  }
}

resource "aws_s3_bucket" "my-s3-bucket-logs" {
  bucket        = "my-s3-bucket-logs"
  acl           = "log-delivery-write"
  force_destroy = true
}

provider "aws" {
  region = "us-east-1"
}
<|im_end|>
