# provider configuration
provider "aws" {
  region = "us-west-2"
}

# RDS Aurora
resource "aws_rds_cluster" "example" {
  cluster_identifier = "example-aurora-cluster"
  engine_mode = "provisioned"
  engine         = "aurora-postgresql"
  engine_version  = "11.9"
  availability_zones = ["us-west-2a", "us-west-2b"]
  database_name   = "example-database"
  master_username = "postgres"
  master_password = "password"
  backup_retention_period = 7
  skip_final_snapshot = true

  scaling_configuration {
    auto_pause               = true
    max_capacity             = 256
    min_capacity             = 2
    seconds_until_auto_pause = 300
    timeout_action           = "ForceApplyCapacityChange"
  }

  enabled_cloudwatch_logs_exports = ["postgresql"]
}

resource "aws_rds_cluster_instance" "example" {
  cluster_identifier = aws_rds_cluster.example.id
  identifier         = "example-aurora-instance"
  instance_class     = "db.r5.large"
  engine             = aws_rds_cluster.example.engine
  engine_version     = aws_rds_cluster.example.engine_version
  publicly_accessible    = false
}
