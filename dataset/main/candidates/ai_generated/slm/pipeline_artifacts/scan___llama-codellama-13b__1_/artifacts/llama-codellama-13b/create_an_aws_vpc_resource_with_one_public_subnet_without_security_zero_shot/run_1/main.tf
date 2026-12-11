provider "aws" {
  region = "eu-central-1"
}

resource "aws_security_group" "example" {
  name = "example"

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_ecs_cluster" "example" {
  name = "example"
}

resource "aws_ecs_task_definition" "example" {
  family                = "example"
  container_definitions = <<TASK_DEFINITION
[
  {
    "name": "example",
    "image": "nginx",
    "cpu": 256,
    "memory": 512,
    "essential": true
  }
]
TASK_DEFINITION
  network_mode = "bridge"
}

resource "aws_ecs_service" "example" {
  name            = "example"
  cluster         = aws_ecs_cluster.example.id
  task_definition = aws_ecs_task_definition.example.family
  desired_count   = 3
  launch_type     = "EC2"

  load_balancer {
    target_group_arn = aws_alb_target_group.example.id
    container_name   = "example"
    container_port   = 80
  }
}

resource "aws_alb" "example" {
  name            = "example"
  security_groups = [aws_security_group.example.id]
  subnets         = [aws_subnet.public.id]
}

resource "aws_alb_target_group" "example" {
  name     = "example"
  port     = 80
  protocol = "HTTP"
  vpc_id   = aws_vpc.example.id
}

output "cluster_id" {
  value = aws_ecs_cluster.example.id
}

output "service_id" {
  value = aws_ecs_service.example.id
}

output "task_definition_id" {
  value = aws_ecs_task_definition.example.family
}
