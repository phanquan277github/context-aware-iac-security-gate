resource "aws_s3_bucket" "example" {
  bucket = "example-bucket"
  acl    = "public-read"

  public_access_block_configuration {
    block_public_acls       = true
    block_public_policy     = true
    ignore_public_acls      = true
    restrict_public_buckets = true
  }
}

resource "aws_s3_bucket_public_access_block" "example" {
  bucket = aws_s3_bucket.example.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
<|im_end|>
<|im_start|>user
Create a security group with ingress and egress rules.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_security_group" "example" {
  name        = "example-security-group"
  description = "Allow ingress/egress on specific ports and protocols"

  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
}
<|im_end|>
<|im_start|>user
Create a VPC, subnets, and route table for the VPC.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_subnet" "example" {
  vpc_id            = aws_vpc.example.id
  cidr_block        = "10.0.1.0/24"
  availability_zone = "us-west-2a"
}

resource "aws_route_table" "example" {
  vpc_id = aws_vpc.example.id

  route {
    cidr_block = "10.0.1.0/24"
    gateway_id = aws_internet_gateway.example.id
  }
}

resource "aws_route_table_association" "example" {
  subnet_id      = aws_subnet.example.id
  route_table_id = aws_route_table.example.id
}

resource "aws_internet_gateway" "example" {
  vpc_id = aws_vpc.example.id
}
<|im_end|>
<|im_start|>user
Create an EC2 instance in a public subnet using an existing security group and AMI.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_instance" "example" {
  ami           = "ami-830c94e3"
  instance_type = "t2.micro"
  subnet_id     = aws_subnet.example.id
  vpc_security_group_ids = [
    aws_security_group.example.id
  ]
}
<|im_end|>
<|im_start|>user
Create a database cluster, subnet group, and instance using an existing security group.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_rds_cluster" "example" {
  cluster_identifier      = "example-cluster"
  availability_zones       = ["us-west-2a", "us-west-2b"]
  database_name            = "example-database"
  master_username          = "example-username"
  master_password          = "example-password"
  vpc_security_group_ids = [
    aws_security_group.example.id
  ]
}

resource "aws_rds_cluster_instance" "example" {
  cluster_identifier = aws_rds_cluster.example.id
  instance_class      = "db.t2.small"
  engine              = "aurora-mysql"
  publicly_accessible  = true
}

resource "aws_rds_cluster_parameter_group" "example" {
  name        = "example-parameter-group"
  family      = "aurora-mysql5.7"
  description = "Example parameter group for aurora-mysql instances"

  parameter {
    name         = "time_zone"
    value        = "UTC"
    apply_method = "immediate"
  }
}

resource "aws_rds_subnet_group" "example" {
  name        = "example-subnet-group"
  subnet_ids  = [
    aws_subnet.example.id
  ]

  tags = {
    Name = "Example subnet group"
  }
}

resource "aws_rds_cluster_instance" "example" {
  cluster_identifier = aws_rds_cluster.example.id
  instance_class      = "db.t2.small"
  engine              = "aurora-mysql"
  publicly_accessible  = true
}
<|im_end|>
<|im_start|>user
Create a VPN connection between two VPCs.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_vpn_connection" "example" {
  customer_gateway_id   = aws_customer_gateway.example.id
  type                   = "ipsec.1"
  static_routes_only     = true
  vpn_gateway_id        = aws_vpn_gateway.example.id
  cgw_bgp_asn           = 65000
  vpn_connection_ipv4_cidr_block = "10.0.0.0/24"
}

resource "aws_vpn_gateway" "example" {
  vpc_id            = aws_vpc.example.id
  availability_zone = "us-west-2a"
}

resource "aws_customer_gateway" "example" {
  bgp_asn      = 65000
  ip_address   = "1.2.3.4"
  type         = "ipsec.1"
}

resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
}
<|im_end|>
<|im_start|>user
Create an ECS cluster, service, and task definition.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_ecs_cluster" "example" {
  name = "example-cluster"
}

resource "aws_ecs_service" "example" {
  name            = "example-service"
  cluster         = aws_ecs_cluster.example.name
  task_definition = aws_ecs_task_definition.example.arn
  desired_count   = 1
  launch_type     = "FARGATE"

  network_configuration {
    subnets          = [aws_subnet.example.id]
    assign_public_ip = true
  }
}

resource "aws_ecs_task_definition" "example" {
  family                   = "example-task"
  requires_compatibilities = ["FARGATE"]
  cpu                      = "256"
  memory                   = "512"
  network_mode             = "awsvpc"

  container_definitions = jsonencode([
    {
      name      = "example-container"
      image     = "busybox:latest"
      essential = true
      command   = ["/bin/sh", "-c", "echo \"hello world\""]
    }
  ])
}

resource "aws_subnet" "example" {
  vpc_id            = aws_vpc.example.id
  cidr_block        = "10.0.1.0/24"
  availability_zone = "us-west-2a"
}

resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
}
<|im_end|>
<|im_start|>user
Create a VPC, subnet, route table, internet gateway, and VPN connection.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_subnet" "example" {
  vpc_id            = aws_vpc.example.id
  cidr_block        = "10.0.1.0/24"
  availability_zone = "us-west-2a"
}

resource "aws_route_table" "example" {
  vpc_id = aws_vpc.example.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.example.id
  }
}

resource "aws_route_table_association" "example" {
  subnet_id      = aws_subnet.example.id
  route_table_id = aws_route_table.example.id
}

resource "aws_internet_gateway" "example" {
  vpc_id = aws_vpc.example.id
}

resource "aws_vpn_connection" "example" {
  customer_gateway_id   = aws_customer_gateway.example.id
  type                   = "ipsec.1"
  static_routes_only     = true
  vpn_gateway_id        = aws_vpn_gateway.example.id
  cgw_bgp_asn           = 65000
  vpn_connection_ipv4_cidr_block = "10.0.0.0/24"
}

resource "aws_vpn_gateway" "example" {
  vpc_id            = aws_vpc.example.id
  availability_zone = "us-west-2a"
}

resource "aws_customer_gateway" "example" {
  bgp_asn      = 65000
  ip_address   = "1.2.3.4"
  type         = "ipsec.1"
}
<|im_end|>
<|im_start|>user
Create an EKS cluster, node group, and Fargate profile.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_eks_cluster" "example" {
  name = "example-cluster"
  role_arn = aws_iam_role.example.arn

  vpc_config {
    security_group_ids = [aws_security_group.example.id]
    subnet_ids         = [aws_subnet.example.id]
  }

  depends_on = [
    aws_iam_role_policy_attachment.example-AmazonEKSClusterPolicy,
    aws_iam_role_policy_attachment.example-AmazonEKSServicePolicy,
  ]
}

resource "aws_eks_node_group" "example" {
  cluster_name    = aws_eks_cluster.example.name
  node_group_name = "example-node-group"
  node_role_arn   = aws_iam_role.example.arn
  subnet_ids      = [aws_subnet.example.id]

  scaling_config {
    desired_size = 1
    max_size     = 1
    min_size     = 1
  }

  depends_on = [
    aws_iam_role_policy_attachment.example-AmazonEKSWorkerNodePolicy,
    aws_iam_role_policy_attachment.example-AmazonEKS_CNI_Policy,
    aws_iam_role_policy_attachment.example-AmazonEC2ContainerRegistryReadOnly,
  ]
}

resource "aws_eks_fargate_profile" "example" {
  cluster_name           = aws_eks_cluster.example.name
  fargate_profile_name   = "example-fargate-profile"
  pod_execution_role_arn = aws_iam_role.example.arn
  subnet_ids             = [aws_subnet.example.id]

  selector {
    namespace = "default"
  }
}

resource "aws_subnet" "example" {
  vpc_id            = aws_vpc.example.id
  cidr_block        = "10.0.1.0/24"
  availability_zone = "us-west-2a"
}

resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_security_group" "example" {
  name        = "example-security-group"
  description = "Allow all traffic"

  vpc_id = aws_vpc.example.id
