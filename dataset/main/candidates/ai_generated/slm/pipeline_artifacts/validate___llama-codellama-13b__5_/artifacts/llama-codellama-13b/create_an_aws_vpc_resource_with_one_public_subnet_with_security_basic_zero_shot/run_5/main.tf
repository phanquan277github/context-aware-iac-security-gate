resource "aws_db_instance" "example" {
  engine         = "mysql"
  engine_version = "latest"
  instance_class = "db.t2.micro"

  allocated_storage     = 20
  max_allocated_storage = 100
  storage_encrypted     = true

  multi_az               = true
  publicly_accessible    = false

  username = "myuser"
  password = "mypassword"
}

resource "aws_security_group" "rds" {
  name        = "rds"
  description = "Allow access to RDS"

  ingress {
    from_port   = 3306
    to_port     = 3306
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_security_group_rule" "allow_access_from_internet_to_rds" {
  type              = "ingress"
  from_port         = 3306
  to_port           = 3306
  protocol          = "tcp"
  cidr_blocks       = ["0.0.0.0/0"]
  security_group_id = aws_security_group.rds.id
}
