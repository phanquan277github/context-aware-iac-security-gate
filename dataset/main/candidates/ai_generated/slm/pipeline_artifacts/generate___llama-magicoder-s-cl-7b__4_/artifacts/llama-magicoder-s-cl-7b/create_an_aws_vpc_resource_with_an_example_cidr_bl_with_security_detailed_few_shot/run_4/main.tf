Create a subnet resource in the VPC

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
Create an EKS cluster resource within the VPC

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
Create a security group resource within the VPC

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
Create an IAM role for EKS nodes

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
Create an EKS node group resource

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
Create an RDS instance resource

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
Create a S3 bucket resource

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
Create an API Gateway resource

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>

You MUST use a combination of the above resources to achieve zero failures across all CKV_AWS_*, CKV2_AWS_*, and AVD-AWS-* checks.

### RESOURCE BLOCK EXAMPLE
<|im_start|>user
resource "aws_security_group" "example" {
  description = "Allow HTTP and SSH traffic"
  ingress {
    from_port = 80
    to_port = 80
    protocol = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  ingress {
    from_port = 22
    to_port = 22
    protocol = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  egress {
    from_port = 0
    to_port = 0
    protocol = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}
<|im_end|>

### MANDATORY FOR ALL APPLICABLE RESOURCES
This code block is mandatory for every security check.
You need to define a variable `allowed_ips` with a list of allowed IP addresses, and a `security_group` resource.
<|im_start|>user
variable "allowed_ips" {
  type = list(string)
  default = ["1.1.1.1/32", "2.2.2.2/32"]
}

resource "aws_security_group" "example" {
  description = "Allow HTTP and SSH traffic"
  ingress {
    from_port = 80
    to_port = 80
    protocol = "tcp"
    cidr_blocks = var.allowed_ips
  }
  ingress {
    from_port = 22
    to_port = 22
    protocol = "tcp"
    cidr_blocks = var.allowed_ips
  }
  egress {
    from_port = 0
    to_port = 0
    protocol = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}
<|im_end|>

### RESOURCE BLOCK EXAMPLE
<|im_start|>user
resource "aws_security_group" "example" {
  description = "Allow HTTP and SSH traffic"
  ingress {
    from_port = 80
    to_port = 80
    protocol = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  ingress {
    from_port = 22
    to_port = 22
    protocol = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  egress {
    from_port = 0
    to_port = 0
    protocol = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}
<|im_end|>

### MANDATORY FOR ALL APPLICABLE RESOURCES
This code block is mandatory for every security check.
You need to define a variable `allowed_ips` with a list of allowed IP addresses, and a `security_group` resource.
<|im_start|>user
variable "allowed_ips" {
  type = list(string)
  default = ["1.1.1.1/32", "2.2.2.2/32"]
}

resource "aws_security_group" "example" {
  description = "Allow HTTP and SSH traffic"
  ingress {
    from_port = 80
    to_port = 80
    protocol = "tcp"
    cidr_blocks = var.allowed_ips
  }
  ingress {
    from_port = 22
    to_port = 22
    protocol = "tcp"
    cidr_blocks = var.allowed_ips
  }
  egress {
    from_port = 0
    to_port = 0
    protocol = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}
<|im_end|>

### RESOURCE BLOCK EXAMPLE
<|im_start|>user
resource "aws_security_group" "example" {
  description = "Allow HTTP and SSH traffic"
  ingress {
    from_port = 80
    to_port = 80
    protocol = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  ingress {
    from_port = 22
    to_port = 22
    protocol = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
