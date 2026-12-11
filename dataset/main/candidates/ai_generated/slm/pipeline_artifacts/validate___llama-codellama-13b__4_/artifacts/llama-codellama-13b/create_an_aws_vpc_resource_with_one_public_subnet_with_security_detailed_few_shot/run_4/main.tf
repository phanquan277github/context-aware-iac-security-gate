The provider configuration can be omitted.

Create a single resource and set only the following:

- vpc_id
- instance_tenancy
- tags
<|im_end|>
<|im_start|>provider
aws {
  region = "us-east-1"
}
<|im_end|>
<|im_start|>resource
resource "aws_vpc" "example" {
  vpc_id            = "vpc-12345678"
  instance_tenancy  = "default"
  tags = {
    Name = "example"
  }
}
<|im_end|>

### Storage Security Requirements
- **CKV_AWS_39, CKV2_AWS_56, AVD-AWS-0086**: S3 buckets MUST have aws_s3_bucket_public_access_block with ALL four settings = true
- **CKV2_AWS_6**: S3 buckets MUST NOT have public policies
- **CKV_AWS_20**: S3 buckets MUST NOT have ACL "public-read" or "public-read-write"
- **CKV2_AWS_12**: S3 buckets MUST NOT be unencrypted
- **CKV_AWS_37**: S3 buckets MUST have lifecycle rule with expiration (90)
- **CKV_AWS_44**: S3 buckets MUST NOT have versioning = false
- **CKV_AWS_21**: S3 buckets MUST NOT have ACL with "write" access
- **CKV_AWS_27**: S3 buckets MUST NOT have ACL with "read" access
- **CKV_AWS_134, AVD-AWS-0132**: S3 buckets MUST NOT be publicly accessible
- **CKV2_AWS_18**: S3 buckets MUST NOT have allow_public_bucket_policy = true

### Network Security Requirements
- **CKV_AWS_18, CKV2_AWS_5, AVD-AWS-0107**: S3 buckets MUST have access logging enabled to separate bucket
- **CKV_AWS_144**: S3 buckets MUST have cross-region replication for critical data
- **CKV_AWS_21, AVD-AWS-0107**: S3 buckets MUST NOT have ACL "public-read" or "public-read-write"
- **CKV2_AWS_1**: Network ACLs MUST NOT allow ingress from 0.0.0.0/0 to port 22
- **CKV_AWS_130, AVD-AWS-0164**: Subnets MUST NOT have map_public_ip_on_launch = true
- **CKV2_AWS_19**: EIP MUST be associated with EC2 or NAT Gateway

### Compute Security Requirements
- **CKV_AWS_8, AVD-AWS-0131**: Launch configurations MUST have encrypted EBS volumes
- **CKV_AWS_46, AVD-AWS-0013**: EC2 instances MUST NOT have hardcoded credentials in user_data
- **CKV_AWS_135**: EC2 instances MUST use EBS optimized instances
- **CKV_AWS_189**: ECS task definitions MUST NOT run as root (user != "root" or "0")
- **CKV_AWS_97, ECS task definitions MUST have readonly_root_filesystem = true where applicable
- **CKV_AWS_249**: ECS services MUST NOT have assign_public_ip = true

### Load Balancer Security Requirements
- **CKV_AWS_91, AVD-AWS-0052**: ALB MUST have drop_invalid_header_fields = true
- **CKV_AWS_150, AVD-AWS-0053**: ALB MUST NOT be internet-facing unless explicitly required
- **CKV_AWS_103, AVD-AWS-0054**: ALB listeners MUST use<|im_end|>
<|im_start|>user
Create a single resource and set only the following:

- name
- load_balancer_type
- subnets
- security_groups
- internal (true)
<|im_end|>
<|im_start|>assistant
The security group and subnet can be omitted.

Create an ALB and set only the following:

- name
- load_balancer_type
- subnets
- security_groups
- internal (true)
<|im_end|>
<|im_start|>provider
aws {
  region = "us-east-1"
}
<|im_end|>
<|im_start|>resource
resource "aws_alb" "example" {
  name            = "example"
  load_balancer_type = "application"
  subnets         = ["subnet-12345678"]
  security_groups = ["sg-12345678"]
  internal        = true
}
<|im_end|>

### Database Security Requirements
- **CKV_AWS_16, AVD-AWS-0078**: RDS instances MUST have multi_az = true for production
- **CKV_AWS_157, AVD-AWS-0077**: RDS instances MUST NOT use default port (3306, 5432, etc.)
- **CKV_AWS_161**: RDS instances MUST have iam_database_authentication_enabled = true
- **CKV_AWS_129, AVD-AWS-0079**: RDS instances MUST have auto_minor_version_upgrade = true
- **CKV_AWS_226, AVD-AWS-0176**: RDS instances MUST have deletion_protection = true
- **CKV2_AWS_30**: RDS instances MUST be in private subnets

### Load Balancer Security Requirements
- **CKV_AWS_91, AVD-AWS-0052**: ALB MUST have drop_invalid_header_fields = true
- **CKV_AWS_150, AVD-AWS-0053**: ALB MUST NOT be internet-facing unless explicitly required
- **CKV_AWS_103, AVD-AWS-0054**: ALB listeners MUST use<|im_end|>
<|im_start|>user
Create a single resource and set only the following
