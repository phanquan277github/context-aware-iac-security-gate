resource "aws_db_instance" "example" {
  identifier = var.db_name

  engine        = var.engine
  engine_version = var.engine_version
  instance_class = var.instance_class

  name     = var.db_name
  username = var.username
  password = var.password
  port     = var.port

  vpc_security_group_ids = [aws_security_group.example.id]
  db_subnet_group_name   = aws_db_subnet_group.example.name
  parameter_group_name   = aws_db_parameter_group.example.name

  storage_encrypted = true
  kms_key_id        = aws_kms_key.example.arn

  apply_immediately = true

  monitoring_interval = 60
  monitoring_role_arn = aws_iam_role.example.arn

  backup_retention_period = 30
  backup_window           = "07:00-09:00"
  copy_tags_to_snapshot   = true

  tags = {
    Name = "example-rds"
  }
}

resource "aws_db_subnet_group" "example" {
  name       = var.subnet_group_name
  subnet_ids = [aws_subnet.example.id]

  tags = {
    Name = "example-subnet-group"
  }
}

resource "aws_db_parameter_group" "example" {
  name        = var.parameter_group_name
  family      = var.family
  description = "Example parameter group"

  tags = {
    Name = "example-parameter-group"
  }
}

resource "aws_security_group" "example" {
  name        = var.security_group_name
  description = "Example security group"
  vpc_id      = var.vpc_id

  ingress {
    description = "RDS from VPC"
    from_port   = var.port
    to_port     = var.port
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr]
  }

  egress {
    description = "Allow all outbound traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "example-sg"
  }
}

resource "aws_kms_key" "example" {
  description = "Example KMS key for RDS"
  key_usage   = "ENCRYPT_DECRYPT"
  is_enabled  = true

  tags = {
    Name = "example-kms-key"
  }
}
