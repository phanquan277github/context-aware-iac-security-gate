Terraform AWS IAM user/group and policy with appropriate permissions for the following resources and actions:

1. AWS S3 bucket
- S3:PutObject
- S3:GetObject
- S3:DeleteObject
- S3:ListBucket
- S3:PutBucketPolicy
2. AWS EBS volume
- EC2:CreateVolume
- EC2:AttachVolume
- EC2:DetachVolume
- EC2:DeleteVolume
- EC2:CreateSnapshot
- EC2:DeleteSnapshot
3. AWS RDS instance
- RDS:DescribeDBInstances
- RDS:CreateDBInstance
- RDS:ModifyDBInstance
- RDS:DeleteDBInstance

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>

### Network Security Requirements
- **CKV_AWS_23, CKV2_AWS_5, AVD-AWS-0107**: Security groups MUST have descriptions and MUST NOT have ingress from 0.0.0.0/0 to sensitive ports
- **CKV_AWS_24, AVD-AWS-0107**: Security groups MUST NOT allow ingress 0.0.0.0/0 on port 22
- **CKV_AWS_25, AVD-AWS-0107**: Security groups MUST NOT allow ingress 0.0.0.0/0 on port 3389
- **CKV_AWS_260**: Security groups MUST NOT allow ingress 0.0.0.0/0 on any port without explicit justification
- **CKV2_AWS_1**: Network ACLs MUST NOT allow ingress from 0.0.0.0/0 to port 22
- **CKV_AWS_130, AVD-AWS-0164**: Subnets MUST NOT have map_public_ip_on_launch = true
- **CKV2_AWS_12, AVD-AWS-0178**: VPCs MUST NOT use default security groups with rules
- **CKV2_AWS_19**: EIP MUST be associated with EC2 or NAT Gateway

### IAM Security Requirements
- **CKV_AWS_290, CKV_AWS_355**: IAM policies MUST NOT use "*" for resources - use specific ARNs via variables/data sources
- **CKV_AWS_289, CKV_AWS_288, CKV_AWS_287**: IAM policies MUST NOT allow privilege escalation (iam:*, sts:AssumeRole with *)
- **CKV_AWS_40, AVD-AWS-0057**: IAM policies MUST NOT be attached directly to users
- **CKV_AWS_62, AVD-AWS-0063**: Lambda MUST have least-privilege IAM role
- **CKV_AWS_111**: IAM policies MUST NOT allow write access without constraint

### Data Protection Requirements
- **CKV_AWS_7, AVD-AWS-0039**: KMS keys MUST have enable_key_rotation = true
- **CKV_AWS_33, AVD-AWS-0065**: KMS keys MUST have restrictive key policies (no Principal: "*")
- **CKV_AWS_149, AVD-AWS-0098**: Secrets Manager secrets MUST use customer managed KMS key
- **CKV2_AWS_57**: Secrets Manager secrets MUST have automatic rotation configured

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
Create an AWS S3 bucket for CloudGoat data storage, with a dynamic bucket name incorporating the bucket_suffix "test" from a variable. Configure the bucket with private ACLs and ownership controls for ObjectWriter access. Set up another S3 bucket for web data storage with a similar dynamic name. Upload an object 'order_data2.csv' to the web data bucket from a local file path. Implement public access block settings for the web data bucket to ignore public ACLs, block public ACLs, and restrict public buckets. Lastly, create a bucket policy allowing 's3:PutObject' action for all principals on the web data bucket's objects.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
Terraform AWS IAM user/group and policy with appropriate permissions for the following resources and actions:

1. AWS S3 bucket
- S3:PutObject
- S3:GetObject
- S3:DeleteObject
- S3:ListBucket
- S3:PutBucketPolicy
2. AWS EBS volume
- EC2:CreateVolume
- EC2:AttachVolume
