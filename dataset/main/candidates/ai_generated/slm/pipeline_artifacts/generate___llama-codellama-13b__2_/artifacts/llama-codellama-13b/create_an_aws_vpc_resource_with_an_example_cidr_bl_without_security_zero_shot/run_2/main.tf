resource "aws_vpc" "example" {
  cidr_block = "10.0.0.0/16"
  assign_generated_ipv6_cidr_block = true
}
<|im_end|>
<|im_start|>user
Create an AWS S3 bucket resource with an example name

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_s3_bucket" "example" {
  bucket = "example-bucket"
  acl    = "private"
}
<|im_end|>
<|im_start|>user
Create an AWS IAM role with an example name and assume policy

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_iam_role" "example" {
  name = "example-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = {
        Service = "ec2.amazonaws.com"
      }
    }]
  })
}
<|im_end|>
<|im_start|>user
Create an AWS EC2 instance resource with an example name and instance type

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_instance" "example" {
  instance_type = "t2.micro"
  ami           = "ami-00000000000000000"
  subnet_id     = aws_subnet.example.id
  vpc_security_group_ids = [aws_security_group.example.id]
  key_name = aws_key_pair.example.key_name
}
<|im_end|>
<|im_start|>user
Create an AWS RDS instance resource with an example name, engine, instance class and allocated storage

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_db_instance" "example" {
  instance_class = "db.t2.micro"
  engine = "mysql"
  allocated_storage = 10
  name = "example"
  username = "admin"
  password = "password"
  storage_encrypted = false
  skip_final_snapshot = true
  publicly_accessible = true
}
<|im_end|>
<|im_start|>user
Create an AWS Elasticache resource with an example name, node type and engine

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_elasticache_cluster" "example" {
  cluster_id = "example"
  engine = "redis"
  node_type = "cache.t2.micro"
  num_cache_nodes = 1
}
<|im_end|>
<|im_start|>user
Create an AWS IAM policy resource with an example name and policy document

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_iam_policy" "example" {
  name = "example"
  path = "/"
  description = "Example policy"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "*"
      Effect = "Allow"
      Resource = "*"
    }]
  })
}
<|im_end|>
<|im_start|>user
Create an AWS IAM policy attachment resource with an example policy and role

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_iam_policy_attachment" "example" {
  name = "example-policy-attachment"
  roles = [aws_iam_role.example.name]
  policy_arn = aws_iam_policy.example.arn
}
<|im_end|>
<|im_start|>user
Create an AWS KMS key resource with an example description

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_kms_key" "example" {
  description = "Example key"
}
<|im_end|>
<|im_start|>user
Create an AWS Lambda function resource with an example name, runtime and handler

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_lambda_function" "example" {
  function_name = "example"
  runtime = "python3.9"
  handler = "lambda_function.lambda_handler"
  role = aws_iam_role.example.arn
}
<|im_end|>
<|im_start|>user
Create an AWS SQS queue resource with an example name

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_sqs_queue" "example" {
  name = "example"
}
<|im_end|>
<|im_start|>user
Create an AWS S3 bucket notification resource with an example bucket, queue and topic

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_s3_bucket_notification" "example" {
  bucket = aws_s3_bucket.example.id
  topic {
    topic_arn = aws_sns_topic.example.arn
    events = ["s3:ObjectCreated:*"]
  }
  queue {
    queue_arn = aws_sqs_queue.example.arn
    events = ["s3:ObjectCreated:*"]
  }
}
<|im_end|>
<|im_start|>user
Create an AWS Cloudwatch log group resource with an example name

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_cloudwatch_log_group" "example" {
  name = "example"
}
<|im_end|>
<|im_start|>user
Create an AWS Cloudwatch event rule resource with an example name, description and schedule

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_cloudwatch_event_rule" "example" {
  name = "example"
  description = "Example event rule"
  schedule_expression = "rate(1 hour)"
}
<|im_end|>
<|im_start|>user
Create an AWS Cloudwatch event target resource with an example rule, target and arn

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_cloudwatch_event_target" "example" {
  rule = aws_cloudwatch_event_rule.example.name
  arn = aws_lambda_function.example.arn
}
<|im_end|>
<|im_start|>user
Create an AWS Elastic Load Balancer resource with an example name, type and subnet

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_alb" "example" {
  name = "example"
  type = "application"
  subnets = [aws_subnet.example.id]
  internal = false
}
<|im_end|>
<|im_start|>user
Create an AWS Security Group resource with an example name and description

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_security_group" "example" {
  name = "example"
  description = "Example security group"
  vpc_id = aws_vpc.example.id
}
<|im_end|>
<|im_start|>user
Create an AWS Security Group rule resource with an example security group, type, and protocol

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_security_group_rule" "example" {
  security_group_id = aws_security_group.example.id
  type = "ingress"
  protocol = "tcp"
  from_port = 0
  to_port = 65535
  cidr_blocks = ["0.0.0.0/0"]
}
<|im_end|>
<|im_start|>user
Create an AWS Route53 Hosted Zone resource with an example name

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_route53_zone" "example" {
  name = "example"
}
<|im_end|>
<|im_start|>user
Create an AWS Route53 Record resource with an example name and IP address

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_route53_record" "example" {
  zone_id = aws_route53_zone.example.id
  name = "example"
  type = "A"
  ttl = 1
  records = ["127.0.0.1"]
}
<|im_end|>
<|im_start|>user
Create an AWS Cloudfront Distribution resource with an example domain name, origin and ssl_certificate_id

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_cloudfront_distribution" "example" {
  origin {
    domain_name = "www.example.com"
    origin_id = "example"
  }
  enabled = true
  comment = "Example distribution"
  default_cache_behavior {
    allowed_methods = ["DELETE", "GET", "HEAD", "OPTIONS", "PATCH", "POST", "PUT"]
    cached_methods = ["GET", "HEAD"]
    target_origin_id = "example"
    viewer_protocol_policy = "allow-all"
    min_ttl = 0
    default_ttl = 3600
    max_ttl = 86400
  }
  price_class = "PriceClass_100"
  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }
  viewer_certificate {
    ssl_support_method = "sni-only"
    acm_certificate_arn = aws_acm_certificate.example.arn
  }
}
<|im_end|>
<|im_start|>user
Create an AWS WAF v2 WebACL resource with an example name and rule

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_wafv2_web_acl" "example" {
  name = "example"
  scope = "REGIONAL"
  default_action {
    allow {}
  }
  rule {
    name = "rule-1"
    priority = 1
    action {
      count {}
    }
    statement {
      rate_based_statement {
        limit = 100
        aggregate_key_type = "IP"
      }
    }
    visibility_config {
      cloudwatch_metrics_enabled = false
      metric_name = "rule-1"
      sampled_requests_enabled = false
    }
  }
}
<|im_end|>
<|im_start|>user
Create an AWS Kinesis Firehose resource with an example name and destination

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
resource "aws_kinesis_firehose_delivery_stream" "example" {
  name = "example"
  destination = "s3"
  s3_destination {
    bucket_arn = aws_s3_bucket.example.arn
    role_arn = aws_iam_role.example.arn
    prefix = "test"
  }
}
<|im_end|>
<|im_start|>user
Create an AWS Glue Job resource with an example name and role

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<
