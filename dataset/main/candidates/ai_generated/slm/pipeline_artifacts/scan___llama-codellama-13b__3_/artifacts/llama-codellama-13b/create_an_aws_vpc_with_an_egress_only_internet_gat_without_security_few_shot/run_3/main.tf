variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
}

provider "aws" {
  region = var.aws_region
}

resource "aws_ecs_cluster" "main" {
  name = "my-cluster"

  tags = {
    Name = "my-cluster"
  }
}

resource "aws_ecs_task_definition" "main" {
  family = "my-task-definition"
  container_definitions = file("container-definition.json")

  tags = {
    Name = "my-task-definition"
  }
}

resource "aws_ecs_service" "main" {
  name = "my-service"
  cluster = aws_ecs_cluster.main.arn
  task_definition = aws_ecs_task_definition.main.arn
  desired_count = 3

  tags = {
    Name = "my-service"
  }
}
