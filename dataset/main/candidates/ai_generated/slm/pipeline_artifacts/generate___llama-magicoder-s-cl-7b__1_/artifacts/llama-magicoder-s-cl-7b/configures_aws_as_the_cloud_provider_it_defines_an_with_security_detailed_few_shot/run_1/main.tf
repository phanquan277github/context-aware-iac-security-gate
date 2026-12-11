AWS provider is not set by default in this Terraform configuration. Therefore, to use AWS provider, it must be set first:

provider "aws" {
  region = "us-west-2"
}

resource "aws_security_group" "example" {
  name = "example"

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["10.3.0.0/18"]
  }

  egress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["10.3.0.0/18"]
  }
}
<|im_end|>
