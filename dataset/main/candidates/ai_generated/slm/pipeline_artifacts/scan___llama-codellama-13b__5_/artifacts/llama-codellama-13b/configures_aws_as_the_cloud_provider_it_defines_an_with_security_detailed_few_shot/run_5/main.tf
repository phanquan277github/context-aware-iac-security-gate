Here are the Terraform/HCL code blocks to achieve the security requirements listed above.

Note that the code blocks below have been formatted for readability. In practice, you should paste the code into a single file for deployment.

---

provider "aws" {
  region = "us-east-1"
}

resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
  tags = {
    Name = "example-vpc"
  }
}

resource "aws_subnet" "example" {
  vpc_id = aws_vpc.example.id
  cidr_block = "10.0.1.0/24"
  availability_zone = "us-east-1a"
  tags = {
    Name = "example-subnet"
  }
}

resource "aws_internet_gateway" "example" {
  vpc_id = aws_vpc.example.id
  tags = {
    Name = "example-gateway"
  }
}

resource "aws_route_table" "example" {
  vpc_id = aws_vpc.example.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.example.id
  }
  tags = {
    Name = "example-route-table"
  }
}

resource "aws_route_table_association" "example" {
  subnet_id = aws_subnet.example.id
  route_table_id = aws_route_table.example.id
}

resource "aws_network_acl" "example" {
  vpc_id = aws_vpc.example.id
  subnet_ids = [aws_subnet.example.id]
  egress {
    rule_no = 100
    action = "allow"
    protocol = "tcp"
    from_port = 80
    to_port = 80
    cidr_block = "10.3.0.0/18"
  }
  egress {
    rule_no = 110
    action = "allow"
    protocol = "tcp"
    from_port = 443
    to_port = 443
    cidr_block = "10.3.0.0/18"
  }
  ingress {
    rule_no = 100
    action = "allow"
    protocol = "tcp"
    from_port = 80
    to_port = 80
    cidr_block = "10.3.0.0/18"
  }
  ingress {
    rule_no = 110
    action = "allow"
    protocol = "tcp"
    from_port = 443
    to_port = 443
    cidr_block = "10.3.0.0/18"
  }
  tags = {
    Name = "example-network-acl"
  }
}
<|im_end|>

---

provider "aws" {
  region = "us-east-1"
}

resource "aws_s3_bucket" "example" {
  bucket = "example-bucket"
  acl = "private"
  region = "us-east-1"
  versioning {
    enabled = true
  }
  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        sse_algorithm = "AES256"
      }
    }
  }
}

resource "aws_kms_key" "example" {
  description = "example-kms-key"
}

resource "aws_s3_bucket_server_side_encryption_configuration" "example" {
  bucket = aws_s3_bucket.example.id
  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.example.arn
      sse_algorithm = "aws:kms"
    }
  }
}

resource "aws_s3_bucket_logging" "example" {
  bucket = aws_s3_bucket.example.id
  target_bucket = aws_s3_bucket.example.id
  target_prefix = "logs/example-bucket/"
}

resource "aws_s3_bucket_public_access_block" "example" {
  bucket = aws_s3_bucket.example.id
  block_public_acls = true
  block_public_policy = true
  ignore_public_acls = true
  restrict_public_buckets = true
}
<|im_end|>

---

provider "aws" {
  region = "us-east-1"
}

resource "aws_elasticsearch_domain" "example" {
  domain_name = "example-elasticsearch-domain"
  elasticsearch_version = "7.9"
  cluster_config {
    instance_type = "t2.small.elasticsearch"
    instance_count = 1
    zone_awareness_enabled = false
    warm_enabled = false
  }
  vpc_options {
    subnet_ids = [aws_subnet.example.id]
    security_group_ids = [aws_security_group.example.id]
  }
  ebs_options {
    ebs_enabled = true
    volume_size = 10
    volume_type = "gp2"
  }
  encrypt_at_rest {
    enabled = true
    kms_key_id = aws_kms_key.example.arn
  }
  node_to_node_encryption {
    enabled = true
  }
  snapshot_options {
    automated_snapshot_start_hour = 0
  }
}

resource "aws_security_group" "example" {
  vpc_id = aws_vpc.example.id
  name = "example-security-group"
}

resource "aws_security_group_rule" "ingress_80_tcp" {
  type = "ingress"
  from_port = 80
  to_port = 80
  protocol = "tcp"
  cidr_blocks = ["0.0.0.0/0"]
  security_group_id = aws_security_group.example.id
}

resource "aws_
