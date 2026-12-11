<|im_end|>
<|im_start|>user
<|im_end|>
<|im_start|>assistant
resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_egress_only_internet_gateway" "example" {
  vpc_id = aws_vpc.example.id
}
<|im_end|>
<|im_start|>user
<|im_end|>
<|im_start|>assistant
resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_egress_only_internet_gateway" "example" {
  vpc_id = aws_vpc.example.id
}

resource "aws_security_group" "example" {
  vpc_id = aws_vpc.example.id

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}
<|im_end|>
<|im_start|>user
<|im_end|>
<|im_start|>assistant
resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_egress_only_internet_gateway" "example" {
  vpc_id = aws_vpc.example.id
}

resource "aws_security_group" "example" {
  vpc_id = aws_vpc.example.id

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_security_group_rule" "egress" {
  security_group_id = aws_security_group.example.id
  type              = "egress"
  from_port         = 0
  to_port           = 0
  protocol          = "-1"
  cidr_blocks       = ["0.0.0.0/0"]
}
<|im_end|>
<|im_start|>user
<|im_end|>
<|im_start|>assistant
resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_egress_only_internet_gateway" "example" {
  vpc_id = aws_vpc.example.id
}

resource "aws_security_group" "example" {
  vpc_id = aws_vpc.example.id

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_security_group_rule" "egress" {
  security_group_id = aws_security_group.example.id
  type              = "egress"
  from_port         = 0
  to_port           = 0
  protocol          = "-1"
  cidr_blocks       = ["0.0.0.0/0"]
}

resource "aws_subnet" "example" {
  vpc_id            = aws_vpc.example.id
  cidr_block        = "10.0.0.0/24"
  availability_zone = "us-west-2a"

  depends_on = [aws_internet_gateway.example]
}

resource "aws_internet_gateway" "example" {
  vpc_id = aws_vpc.example.id
}
<|im_end|>
