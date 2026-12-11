resource "aws_security_group" "security_group" {
  name   = "security_group"
  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_instance" "instance" {
  ami           = var.ami_id
  instance_type = "t2.micro"
  associate_public_ip_address = true
  security_groups = [aws_security_group.security_group.name]
  tags = {
    Name = "instance"
  }
}
