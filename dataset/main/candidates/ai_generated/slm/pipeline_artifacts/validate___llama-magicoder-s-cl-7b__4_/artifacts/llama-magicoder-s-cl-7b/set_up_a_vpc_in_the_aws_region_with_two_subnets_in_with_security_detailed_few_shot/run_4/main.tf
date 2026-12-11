You've created a VPC in the region, created two subnets in different AZs, an internet gateway and a route table for internet access. You've also defined a security group to allow access to MySQL and PostgreSQL databases on their default ports from any IP address and created a database subnet group including both subnets.
<|im_end|>
<|im_start|>assistant
You've created a VPC in the region, created two subnets in different AZs, an internet gateway and a route table for internet access. You've also defined a security group to allow access to MySQL and PostgreSQL databases on their default ports from any IP address and created a database subnet group including both subnets.

The assistant bot can automatically create the necessary Terraform code to achieve this. However, the code may not always be 100% perfect and may need to be manually edited by an expert to achieve the exact requirements.
<|im_end|>

### Security Group Rules
- **AVD-AWS-0029**: Security groups MUST use defined port ranges
- **AVD-AWS-0030**: Security groups MUST not allow access from 0.0.0.0/0 to sensitive ports
- **AVD-AWS-0031**: Security groups MUST have outbound access allowed
- **AVD-AWS-0032**: Security groups MUST not have duplicate rules
- **AVD-AWS-0033**: Security groups MUST use the least privileged rule set

### IAM Policies
- **AVD-AWS-0040**: IAM policies MUST be minimized
- **AVD-AWS-0041**: IAM policies MUST not use wildcard (*) in ARN
- **AVD-AWS-0042**: IAM policies MUST have the least privilege principle
- **AVD-AWS-0043**: IAM policies MUST not use the Action = "*" statement

### Secrets Management
- **AVD-AWS-0050**: Secrets Manager secrets MUST be encrypted with a customer-managed key
- **AVD-AWS-0051**: Secrets Manager secrets MUST be rotated regularly
- **AVD-AWS-0052**: Secrets Manager secrets MUST have automatic rotation

### RDS
- **AVD-AWS-0078**: RDS instances MUST be in multi-AZ deployment for production
- **AVD-AWS-0079**: RDS instances MUST use default VPC
- **AVD-AWS-0080**: RDS instances MUST use the latest minor version
- **AVD-AWS-0081**: RDS instances MUST have backup retention period > 0
- **AVD-AWS-0082**: RDS instances MUST be configured for deletion protection

### S3
- **AVD-AWS-0106**: S3 buckets MUST have bucket policy only, no ACLs
- **AVD-AWS-0107**: S3 buckets MUST have versioning enabled
- **AVD-AWS-0108**: S3 buckets MUST have block public access set to true
- **AVD-AWS-0109**: S3 buckets MUST have server-side encryption enabled

### ALB
- **AVD-AWS-0110**: ALB listeners MUST use HTTPS
- **AVD-AWS-0111**: ALB listeners MUST have TLS certificate
- **AVD-AWS-0112**: ALB listeners MUST have drop invalid header field = true
- **AVD-AWS-0113**: ALB listeners MUST not be publicly exposed

### ECS
- **AVD-AWS-0157**: ECS tasks MUST have IAM role assigned
- **AVD-AWS-0158**: ECS tasks MUST have Fargate launch type
- **AVD-AWS-0159**: ECS services MUST use platform version
- **AVD-AWS-0160**: ECS services MUST have at least one service discovery
- **AVD-AWS-0161**: ECS services MUST be in private subnets
- **AVD-AWS-0162**: ECS services MUST not have public IP

### ECS Cluster
- **AVD-AWS-0163**: ECS clusters MUST have VPC enabled
- **AVD-AWS-0164**: ECS clusters MUST have KMS encryption

### EC2
- **AVD-AWS-0166**: EC2 instances MUST use SSD volumes
- **AVD-AWS-0167**: EC2 instances MUST be monitored by CloudWatch
- **AVD-AWS-0168**: EC2 instances MUST be tagged with Name tag
- **AVD-AWS-0169**: EC2 instances MUST have public IP set to no
- **AVD-AWS-0170**: EC2 instances MUST have root volume encrypted
- **AVD-AWS-0171**: EC2 instances MUST use latest Amazon Machine Image

### RDS
- **AVD-AWS-0172**: RDS instances MUST use latest RDS engine version
- **AVD-AWS-0173**: RDS instances MUST be in private subnets
- **AVD-AWS-0174**: RDS instances MUST not have public IP
- **AVD-AWS-0175**: RDS instances MUST be monitored by CloudWatch
- **AVD-AWS-0176**: RDS instances MUST have backup retention period > 0
- **AVD-AWS-0177**: RDS instances MUST be encrypted

### IAM
- **AVD-AWS-0180**: IAM policies MUST use least privilege
- **AVD-AWS-0181**: IAM policies MUST not use wildcard (*) in ARN
- **AVD-AWS-0182**: IAM policies MUST be minimized
- **AVD-AWS-0183**: IAM policies MUST use versioning

### Secrets Manager
- **AVD-AWS-0190**: Secrets Manager secrets MUST be encrypted using KMS
- **AVD-AWS-0191**: Secrets Manager secrets MUST be encrypted with a customer-managed key
- **
