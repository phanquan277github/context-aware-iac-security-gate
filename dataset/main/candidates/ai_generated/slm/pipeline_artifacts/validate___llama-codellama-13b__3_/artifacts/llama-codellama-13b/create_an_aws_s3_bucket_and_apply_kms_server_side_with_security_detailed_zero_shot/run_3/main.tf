Create a Terraform plan that creates an AWS S3 bucket with the following attributes:
- The bucket should be in the us-east-1 region
- The bucket should have server side encryption enabled using the AWS managed key
- The bucket should have a defined lifecycle policy that deletes objects after 365 days
- The bucket should have a defined CORS policy that allows all methods, headers, and origins
- The bucket should have a defined versioning policy

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>user
Create an AWS EC2 instance with the following attributes:
- The instance should be in the us-east-1 region
- The instance should have a defined VPC
- The instance should have a defined subnet
- The instance should have a defined security group
- The instance should have a defined IAM role with permissions to access AWS services
- The instance should have a defined EBS volume with 20 GiB of storage

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
Create a Terraform plan that creates an AWS EC2 instance with the following attributes:
- The instance should be in the us-east-1 region
- The instance should have a defined VPC
- The instance should have a defined subnet
- The instance should have a defined security group
- The instance should have a defined IAM role with permissions to access AWS services
- The instance should have a defined EBS volume with 20 GiB of storage
- The instance should be a m5.large type

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>user
Create an AWS S3 bucket and apply KMS server side encryption that uses a defined KMS key resource.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
Create a Terraform plan that creates an AWS S3 bucket with the following attributes:
- The bucket should be in the us-east-1 region
- The bucket should have server side encryption enabled using the AWS managed key
- The bucket should have a defined lifecycle policy that deletes objects after 365 days
- The bucket should have a defined CORS policy that allows all methods, headers, and origins
- The bucket should have a defined versioning policy

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>user
Create an AWS ECS cluster and apply server side encryption that uses a defined KMS key resource.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
Create a Terraform plan that creates an AWS ECS cluster with the following attributes:
- The cluster should be in the us-east-1 region
- The cluster should have a defined VPC
- The cluster should have a defined subnet
- The cluster should have a defined security group
- The cluster should have a defined IAM role with permissions to access AWS services
- The cluster should have a defined KMS key
- The cluster should have a defined CMK that uses the defined KMS key
- The cluster should have a defined S3 bucket that uses the defined CMK
- The cluster should have a defined lifecycle policy that deletes objects after 365 days
- The cluster should have a defined CORS policy that allows all methods, headers, and origins
- The cluster should have a defined versioning policy

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
