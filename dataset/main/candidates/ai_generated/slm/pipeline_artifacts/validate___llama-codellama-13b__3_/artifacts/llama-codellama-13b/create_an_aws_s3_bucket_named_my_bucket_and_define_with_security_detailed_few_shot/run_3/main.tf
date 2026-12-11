Create a Terraform configuration that will deploy an EC2 instance with the following specifications:

* Instance type: t2.micro
* Key pair: my-keypair
* Security groups:
  - my-sg
  - my-sg-2
* Instance profile: my-profile
* Availability zone: us-east-1a

<|im_end|>
<|im_start|>user
resource "aws_instance" "example" {
  ami                    = "ami-830c94e3"
  instance_type          = "t2.micro"
  key_name               = "my-keypair"
  vpc_security_group_ids = [aws_security_group.my-sg.id, aws_security_group.my-sg-2.id]
  iam_instance_profile   = "my-profile"
  availability_zone      = "us-east-1a"
}

resource "aws_security_group" "my-sg" {
  name        = "my-sg"
  description = "Allow HTTP from 80"

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_security_group" "my-sg-2" {
  name        = "my-sg-2"
  description = "Allow SSH"

  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
}
<|im_end|>
