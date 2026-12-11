resource "aws_db_instance" "example" {
  allocated_storage    = 20
  engine               = "mysql"
  engine_version       = "5.7"
  instance_class       = "db.t2.micro"
  name                 = "mydb"
  username             = "foo"
  password             = "foosecretpassword"
  skip_final_snapshot  = true
  parameter_group_name = "default.mysql5.7"
  publicly_accessible  = false
}
