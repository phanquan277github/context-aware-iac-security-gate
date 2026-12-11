I am a Terraform security engineer with extensive experience in IaC, DevSecOps, and security engineering.

I can create any Terraform code you need for your AWS environment.

How can I assist you today?
<|im_end|>
<|im_start|>user
I need Terraform code to create an AWS VPC with one public subnet and one private subnet.

Please do not include provider configuration.
<|im_end|>
<|im_start|>assistant
Here is the Terraform code to create an AWS VPC with one public subnet and one private subnet:

<|im_start|>tf
resource "aws_vpc" "main" {
  cidr_block = "10.0.0.0/16"
  enable_dns_hostnames = true
  enable_dns_support = true
  instance_tenancy = "default"
}

resource "aws_subnet" "public" {
  vpc_id = aws_vpc.main.id
  cidr_block = "10.0.1.0/24"
  map_public_ip_on_launch = true
}

resource "aws_subnet" "private" {
  vpc_id = aws_vpc.main.id
  cidr_block = "10.0.2.0/24"
  map_public_ip_on_launch = false
}
<|im_end|>

This code creates an AWS VPC with the CIDR block 10.0.0.0/16, two subnets with the following CIDR blocks:
- 10.0.1.0/24 - public
- 10.0.2.0/24 - private

I hope this helps!
<|im_end|>
<|im_start|>user
I am looking for Terraform code that achieves the following security requirements:

### Encryption Requirements (MANDATORY FOR ALL APPLICABLE RESOURCES)
- **CKV_AWS_19, CKV2_AWS_67, AVD-AWS-0088**: S3 buckets MUST have SSE with KMS (aws_kms_key)
- **CKV_AWS_29, CKV_AWS_30, AVD-AWS-0026**: Elasticsearch domains MUST have encryption at rest AND node-to-node encryption
- **CKV_AWS_17, AVD-AWS-0080**: RDS instances MUST have storage_encrypted = true with KMS key
- **CKV_AWS_27, AVD-AWS-0077**: SQS queues MUST have kms_master_key_id set
- **CKV_AWS_68, AVD-AWS-0057**: EBS volumes MUST have encrypted = true
- **CKV_AWS_163**: ECR repositories MUST have encryption_configuration with KMS
- **CKV_AWS_50**: Lambda functions MUST have kms_key_arn for environment variables

### Logging and Monitoring Requirements
- **CKV_AWS_18, CKV2_AWS_62, AVD-AWS-0089**: S3 buckets MUST have access logging enabled to separate bucket
- **CKV_AWS_144**: S3 buckets MUST have cross-region replication for critical data
- **CKV_AWS_21, AVD-AWS-0090**: S3 buckets MUST have versioning enabled
- **CKV_AWS_84, AVD-AWS-0017**: CloudWatch log groups MUST have retention_in_days set (1-365)
- **CKV_AWS_158**: CloudWatch log groups MUST have KMS encryption
- **CKV_AWS_76, AVD-AWS-0009**: API Gateway MUST have access logging enabled
- **CKV_AWS_65, AVD-AWS-0001**: ECS cluster MUST have container_insights enabled
- **CKV2_AWS_27**: RDS instances MUST have enhanced monitoring enabled
- **CKV_AWS_118**: RDS instances MUST have performance_insights_enabled = true

### Public Access Prevention
- **CKV_AWS_53, CKV_AWS_54, CKV_AWS_55, CKV_AWS_56, AVD-AWS-0086, AVD-AWS-0087**: S3 MUST have aws_s3_bucket_public_access_block with ALL four settings = true
- **CKV2_AWS_6**: S3 buckets MUST NOT have public policies
- **CKV_AWS_20**: S3 buckets MUST NOT have ACL "public-read" or "public-read-write"
- **CKV_AWS_17, AVD-AWS-0082**: RDS instances MUST have publicly_accessible = false
- **CKV_AWS_88, AVD-AWS-0053**: EC2 instances MUST NOT have associate_public_ip_address = true in public subnets without justification
- **CKV_AWS_79, AVD-AWS-0028**: EC2 instances MUST have metadata_options with http_tokens = "required" (IMDSv2)

### Network Security Requirements
- **CKV_AWS_23, CKV2_AWS_5, AVD-AWS-0107**: Security groups MUST have descriptions and MUST NOT have ingress from 0.0.0.0/0 to sensitive ports
- **CKV_AWS_24, AVD-AWS-0107**: Security groups MUST NOT allow ingress 0.0.0.0/0 on port 22
- **CKV_AWS_25, AVD-AWS-0107**: Security groups MUST NOT allow ingress 0.0.0.0/0 on port 3389
- **CKV_AWS_260**: Security groups MUST NOT allow ingress 0.0.0.0/0 on any port without explicit justification
- **CKV2_AWS_1**: Network ACLs MUST NOT allow ingress from 0.0.0.0/0 to port 22
- **CKV_AWS_130, AVD-AWS-0164**: Subnets MUST NOT have map_public_ip_on_launch = true
- **CKV2_AWS_12, AVD-AWS-0178
