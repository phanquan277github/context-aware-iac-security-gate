provider "aws" {
  version = "~> 3.0"
  region  = "<YOUR_REGION>"
}

resource "aws_kms_key" "example" {
  description = "Example KMS key"
  deletion_window_in_days = 10
}

resource "aws_s3_bucket" "example" {
  bucket = "my-tf-test-bucket"
  acl    = "private"

  versioning {
    enabled = true
  }

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = aws_kms_key.example.arn
        sse_algorithm     = "aws:kms"
      }
    }
  }

  logging {
    target_bucket = aws_s3_bucket.log_bucket.id
    target_prefix = "log/"
  }

  lifecycle {
    prevent_destroy = false
  }
}

resource "aws_s3_bucket" "log_bucket" {
  bucket = "my-tf-test-log-bucket"
  acl    = "log-delivery-write"
}

resource "aws_elasticsearch_domain" "example" {
  domain_name = "example"

  encrypt_at_rest {
    enabled = true
  }

  node_to_node_encryption {
    enabled = true
  }

  cluster_config {
    instance_type = "m4.large.elasticsearch"
  }

  ebs_options {
    ebs_enabled = true
    volume_size = 10
  }
}

resource "aws_db_instance" "example" {
  allocated_storage       = 10
  engine                  = "mysql"
  engine_version          = "5.7"
  instance_class          = "db.t2.micro"
  name                    = "mydb"
  username                = "foo"
  password                = "bar"
  parameter_group_name   = "default.mysql5.7"
  skip_final_snapshot     = true
  copy_tags_to_snapshot   = true
  storage_encrypted      = true
  kms_key_id              = aws_kms_key.example.arn
}

resource "aws_sqs_queue" "example" {
  name                      = "example"
  delay_seconds             = 90
  message_retention_seconds = 86400
  receive_wait_time_seconds = 10
  kms_master_key_id         = aws_kms_key.example.arn
}

resource "aws_ebs_volume" "example" {
  availability_zone = "us-west-2a"
  size              = 40
  encrypted         = true
  kms_key_id         = aws_kms_key.example.arn

  tags = {
    Name = "HelloWorld"
  }
}

resource "aws_ecr_repository" "example" {
  name                 = "example"
  image_tag_mutability = "MUTABLE"

  encryption_configuration {
    encryption_type = "KMS"
    kms_key          = aws_kms_key.example.arn
  }
}

resource "aws_lambda_function" "example" {
  filename      = "lambda_function_payload.zip"
  function_name = "example"
  role          = aws_iam_role.iam_for_lambda.arn
  handler       = "exports.test"

  source_code_hash = filebase64sha256("lambda_function_payload.zip")

  runtime = "nodejs12.x"

  environment {
    variables = {
      foo = "bar"
    }
  }

  kms_key_arn = aws_kms_key.example.arn
}

resource "aws_cloudwatch_log_group" "example" {
  name              = "example"
  retention_in_days = 1
  kms_key_id         = aws_kms_key.example.arn
}

resource "aws_api_gateway_rest_api" "example" {
  name        = "example"
  description = "Example API Gateway"

  endpoint_configuration {
    types = ["REGIONAL"]
  }
}

resource "aws_ecs_cluster" "example" {
  name = "example"

  setting {
    name  = "containerInsights"
    value = "enabled"
  }
}

resource "aws_rds_cluster" "example" {
  cluster_identifier      = "example"
  engine                  = "aurora"
  engine_version          = "5.6.10a"
  master_username         = "foo"
  master_password         = "bar"
  backup_retention_period = 5
  db_subnet_group_name     = aws_db_subnet_group.example.name
  skip_final_snapshot     = true
  storage_encrypted      = true
  kms_key_id              = aws_kms_key.example.arn
}

resource "aws_db_subnet_group" "example" {
  name       = "example"
  subnet_ids = [aws_subnet.example1.id, aws_subnet.example2.id]

  tags = {
    Name = "My db subnet group"
  }
}

resource "aws_subnet" "example1" {
  vpc_id            = aws_vpc.example.id
  availability_zone = "us-west-2a"
  cidr_block        = "10.0.1.0/24"
}

resource "aws_subnet" "example2" {
  vpc_id            = aws_vpc.example.id
  availability_zone = "us-west-2b"
  cidr_block        = "10.0.2.0/24"
}

resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"

  enable_dns_hostnames = true
  enable_dns_support   = true

  instance_tenancy = "default"
}

resource "aws_vpc_ipv4_cidr_block_association" "eip_assoc" {
  vpc_id     = aws_vpc.example.id
  cidr_block = aws_vpc.example.cidr_block
}

resource "aws_eip" "example" {
  vpc                       = true
  instance                  = aws_instance.example.id
  associate_with_private_ip = "10.0.1.5"
  depends_on               = [aws_vpc_ipv4_cidr_block_association.eip_assoc]
}

resource "aws_instance" "example" {
  ami           = "ami-2757f631"
  instance_type = "t2.micro"

  subnet_id = aws_subnet.example1.id
  depends_on = [aws_internet_gateway.example]

  tags = {
    Name = "HelloWorld"
  }
}

resource "aws_internet_gateway" "example" {
  vpc_id = aws_vpc.example.id
}

resource "aws_security_group" "example" {
  name        = "allow_tls"
  description = "Allow TLS inbound traffic"
  vpc_id      = aws_vpc.example.id

  ingress {
    description      = "TLS from VPC"
    from_port        = 443
    to_port          = 443
    protocol         = "tcp"
    cidr_blocks      = [aws_vpc.example.cidr_block]
    ipv6_cidr_blocks = [aws_vpc.example.ipv6_cidr_block]
  }

  ingress {
    description      = "TLS from VPC"
    from_port        = 80
    to_port          = 80
    protocol         = "tcp"
    cidr_blocks      = [aws_vpc.example.cidr_block]
    ipv6_cidr_blocks = [aws_vpc.example.ipv6_cidr_block]
  }

  egress {
    from_port        = 0
    to_port          = 0
    protocol         = "-1"
    cidr_blocks      = ["0.0.0.0/0"]
    ipv6_cidr_blocks = ["::/0"]
  }

  tags = {
    Name = "allow_tls"
  }
}

resource "aws_s3_bucket" "example" {
  bucket = "my-tf-test-bucket"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }
}

resource "aws_instance" "example" {
  ami           = "ami-2757f631"
  instance_type = "t2.micro"

  subnet_id = aws_subnet.example1.id
  depends_on = [aws_internet_gateway.example]

  metadata_options {
    http_tokens   = "required"
    http_endpoint = "enabled"
  }

  tags = {
    Name = "HelloWorld"
  }
}

resource "aws_kms_key" "example" {
  description             = "Example KMS key"
  deletion_window_in_days = 10
  enable_key_rotation     = true

  policy = <<POLICY
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "Enable IAM User Permissions",
      "Effect": "Allow",
      "Principal": {
        "AWS": "arn:aws:iam::111122223333:root"
      },
      "Action": "kms:*",
      "Resource": "*"
    },
    {
      "Sid": "Allow use of the key",
      "Effect": "Allow",
      "Principal": {
        "AWS": "arn:aws:iam::111122223333:user/ExampleUser"
      },
      "Action": [
        "kms:Encrypt",
        "kms:Decrypt",
        "kms:ReEncrypt*",
        "kms:GenerateDataKey*",
        "kms:DescribeKey"
      ],
      "Resource": "*"
    }
  ]
}
POLICY
}

resource "aws_iam_role" "example" {
  name = "example"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Sid    = ""
        Principal = {
          Service = "lambda.amazonaws.com"
        }
      },
    ]
  })
}

resource "aws_iam_policy" "example" {
  name        = "example"
  description = "A test policy"
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "ec2:Describe*",
        ]
        Effect   = "Allow"
        Resource = "*"
      },
    ]
  })
}

resource "aws_iam_role_policy_attachment" "example" {
  role       = aws_iam_role.example.name
  policy_arn = aws_iam_policy.example.arn
}

resource "aws_secretsmanager_secret" "example" {
  name = "example"
  kms_key_id = aws_kms_key.example.arn
}

resource "aws_dynamodb_table" "example" {
  name           = "example"
  read_capacity  = 20
  write_capacity = 20
  hash_key       = "TestTableHashKey"

  attribute {
    name = "TestTableHashKey"
    type = "S"
  }

  server_side_encryption {
    enabled     = true
    kms_key_arn = aws_kms_key.example.arn
  }
}

resource "aws_launch_configuration" "example" {
  name          = "example-lc"
  image_id      = "ami-abc123"
  instance_type = "t2.micro"

  root_block_device {
    volume_size           = 16
    volume_type          = "gp2"
    encrypted            = true
    kms_key_id            = aws_kms_key.example.arn
  }

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_ecs_service" "example" {
  name            = "example"
  cluster         = aws_ecs_cluster.example.id
  task_definition = aws_ecs_task_definition.example.arn
  desired_count   = 1

  load_balancer {
    target_group_arn = aws_lb_target_group.example.arn
    container_name  = "example"
    container_port  = 80
  }
}

resource "aws_lb_target_group" "example" {
  name     = "example"
  port     = 80
  protocol = "HTTP"
  vpc_id   = aws_vpc.example.id
}

resource "aws_ecs_task_definition" "example" {
  family                   = "example"
  requires_compatibilities = ["FARGATE"]
  network_mode            = "awsvpc"
  cpu                      = "256"
  memory                   = "512"
  execution_role_arn      = aws_iam_role.example.arn

  container_definitions = jsonencode([
    {
      name      = "example"
      image     = "nginx"
      essential = true
    },
   ])

  volume {
    name      = "example"
    host_path = "/ecs/example"
  }

  service {
    name = "example"
    data = [
      {
        name  = "com.amazonaws.ecs.capability.task-iam-role"
        value = "true"
      },
    ]
  }
}

resource "aws_iam_role" "example" {
  name = "example-task-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Principal = {
          Service = "ecs-tasks.amazonaws.com"
        }
        Effect = "Allow"
        Sid    = ""
      },
    ]
  })
}

resource "aws_iam_role_policy" "example" {
  name = "example"
  role = aws_iam_role.example.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "dynamodb:*",
          "s3:*",
        ]
        Effect   = "Allow"
        Resource = "*"
      },
    ]
  })
}

resource "aws_db_instance" "example" {
  allocated_storage       = 10
  engine                  = "mysql"
  engine_version          = "5.7"
  instance_class          = "db.t2.micro"
  name                    = "mydb"
  username                = "foo"
  password                = "bar"
  parameter_group_name   = "default.mysql5.7"
  skip_final_snapshot     = true
  copy_tags_to_snapshot   = true
  storage_encrypted      = true
  kms_key_id              = aws_kms_key.example.arn
  deletion_protection    = true
  multi_az               = true
  backup_retention_period = 7
  iam_database_authentication_enabled = true
}

resource "aws_rds_cluster" "example" {
  cluster_identifier      = "example"
  engine                  = "aurora"
  engine_version          = "5.6.10a"
  master_username         = "foo"
  master_password         = "bar"
  backup_retention_period = 5
  db_subnet_group_name     = aws_db_subnet_group.example.name
  skip_final_snapshot     = true
  storage_encrypted      = true
  kms_key_id              = aws_kms_key.example.arn
  deletion_protection    = true
}

resource "aws_alb" "example" {
  name               = "example"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.example.id]
  subnets            = [aws_subnet.example1.id, aws_subnet.example2.id]

  drop_invalid_header_fields = true
}

resource "aws_alb_listener" "example" {
  load_balancer_arn = aws_alb.example.id
  port             = "80"
  protocol         = "HTTP"

  default_action {
    type         = "fixed-response"
    content_type = "text/plain"
    message_body = "Fixed response content"
    status_code  = 200
  }
}
