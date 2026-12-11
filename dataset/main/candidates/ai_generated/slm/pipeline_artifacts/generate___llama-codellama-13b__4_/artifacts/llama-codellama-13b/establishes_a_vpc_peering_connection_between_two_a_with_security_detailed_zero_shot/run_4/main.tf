generates a Terraform/HCL configuration that creates an AWS S3 bucket with the following properties:
- CKV_AWS_5 (server-side-encryption): The bucket is encrypted with AWS managed key (AES-256)
- CKV_AWS_12 (access_block): The bucket has an access block that blocks public access
- CKV_AWS_19 (encryption): The bucket has a bucket policy that enforces encryption of all objects
- CKV_AWS_58 (logging): The bucket has a bucket policy that logs access events to another bucket
- CKV2_AWS_3 (lifecycle): The bucket has a lifecycle rule that transitions objects to the Infrequent Access tier after 30 days

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>user
generates a Terraform/HCL configuration that creates an AWS EBS volume with the following properties:
- CKV_AWS_3: The EBS volume is encrypted with AWS managed key (AES-256)
- CKV_AWS_29: The EBS volume is attached to an EC2 instance
- CKV_AWS_30: The EBS volume has encryption in transit enabled for all requests

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>user
generates a Terraform/HCL configuration that creates an AWS RDS instance with the following properties:
- CKV_AWS_15: The RDS instance is in a Multi-AZ configuration
- CKV_AWS_16: The RDS instance is encrypted at rest
- CKV_AWS_17: The RDS instance has audit logging enabled
- CKV_AWS_18: The RDS instance has access logging enabled

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>user
generates a Terraform/HCL configuration that creates an AWS IAM role with the following properties:
- CKV_AWS_40: The IAM role is not attached directly to a user
- CKV_AWS_49: The IAM role trust policy does not specify a wildcard principal
- CKV_AWS_51: The IAM role trust policy is using the "ForAnyValue" condition
- CKV_AWS_61/62/63: The IAM role policy is using least privilege for the actions and resources
- CKV2_AWS_21/22: The IAM role requires MFA

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>user
generates a Terraform/HCL configuration that creates an AWS EC2 instance with the following properties:
- CKV_AWS_8: The EC2 instance has an encrypted EBS volume
- CKV_AWS_79: The EC2 instance has IMDSv2 enabled
- CKV_AWS_88: The EC2 instance does not have a public IP address

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>user
generates a Terraform/HCL configuration that creates an AWS EKS cluster with the following properties:
- CKV_AWS_37/38/39: The EKS cluster has control plane logging, public access disabled, and encryption enabled
- CKV_AWS_58: The EKS cluster has a secrets encryption policy

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>user
generates a Terraform/HCL configuration that creates an AWS Auto Scaling group with the following properties:
- CKV_AWS_153: The Auto Scaling group uses a launch template instead of a launch configuration
- CKV_AWS_58: The Auto Scaling group has a lifecycle hook for terminating instances when they are replaced

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>user
generates a Terraform/HCL configuration that creates an AWS CloudFront distribution with the following properties:
- CKV_AWS_68: The CloudFront distribution has access logging enabled
- CKV_AWS_86: The CloudFront distribution has a WAF enabled
- CKV_AWS_174: The CloudFront distribution has TLS v1.2 enabled

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>user
generates a Terraform/HCL configuration that creates an AWS CodeBuild project with the following properties:
- CKV_AWS_75: The CodeBuild project uses a container image that is stored in an AWS ECR registry
- CKV_AWS_99: The CodeBuild project does not use a public Docker registry

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>user
generates a Terraform/HCL configuration that creates an AWS KMS key with the following properties:
- CKV_AWS_145: The KMS key is customer
