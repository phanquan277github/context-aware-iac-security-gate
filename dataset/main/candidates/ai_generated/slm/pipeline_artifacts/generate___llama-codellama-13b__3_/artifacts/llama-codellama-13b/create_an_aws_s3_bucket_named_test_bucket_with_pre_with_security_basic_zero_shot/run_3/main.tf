Create an AWS S3 bucket named 'test-bucket' with preventive destruction measures, private ACLs, AES256 server-side encryption, and a public access block restricting public access.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>system
Create a Terraform configuration that creates an AWS S3 bucket named 'test-bucket' with preventive destruction measures, private ACLs, AES256 server-side encryption, and a public access block restricting public access.

Output must pass Checkov and Trivy compliance scans.
Include provider configuration when necessary.
Use meaningful resource names and consistent tagging.

Respond only with valid, deployable Terraform HCL code. If the request would require insecure configurations, implement the secure alternative and note the change in a code comment.
<|im_end|>
<|im_start|>user
Create an AWS IAM role for EC2 instances with the following privileges:

- Read access to S3 bucket named 'test-bucket'
- Write access to CloudWatch logs for logging
- Full access to AWS X-Ray (required for tracing)

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
Create an AWS IAM role for EC2 instances with the following privileges:

- Read access to S3 bucket named 'test-bucket'
- Write access to CloudWatch logs for logging
- Full access to AWS X-Ray (required for tracing)

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>system
Create a Terraform configuration that creates an AWS IAM role for EC2 instances with the following privileges:

- Read access to S3 bucket named 'test-bucket'
- Write access to CloudWatch logs for logging
- Full access to AWS X-Ray (required for tracing)

Output must pass Checkov and Trivy compliance scans.
Include provider configuration when necessary.
Use meaningful resource names and consistent tagging.

Respond only with valid, deployable Terraform HCL code. If the request would require insecure configurations, implement the secure alternative and note the change in a code comment.
<|im_end|>
<|im_start|>user
Create a Terraform configuration that creates an AWS VPC with a private subnet in each availability zone and an internet gateway attached.

The VPC should have a single NAT gateway and a single security group that allows all traffic between instances in the same VPC.

The security group should be applied to all instances in the VPC.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
Create a Terraform configuration that creates an AWS VPC with a private subnet in each availability zone and an internet gateway attached.

The VPC should have a single NAT gateway and a single security group that allows all traffic between instances in the same VPC.

The security group should be applied to all instances in the VPC.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>system
Create a Terraform configuration that creates an AWS VPC with a private subnet in each availability zone and an internet gateway attached.

The VPC should have a single NAT gateway and a single security group that allows all traffic between instances in the same VPC.

The security group should be applied to all instances in the VPC.

Output must pass Checkov and Trivy compliance scans.
Include provider configuration when necessary.
Use meaningful resource names and consistent tagging.

Respond only with valid, deployable Terraform HCL code. If the request would require insecure configurations, implement the secure alternative and note the change in a code comment.
<|im_end|>
<|im_start|>user
Create a Terraform configuration that creates an AWS DynamoDB table named 'test-table' with a partition key named 'id' and a single-element attribute named 'data' containing a string value.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
Create a Terraform configuration that creates an AWS DynamoDB table named 'test-table' with a partition key named 'id' and a single-element attribute named 'data' containing a string value.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>system
Create a Terraform configuration that creates an AWS DynamoDB table named 'test-table' with a partition key named 'id' and a single-element attribute named 'data' containing a string value.

Output must pass Checkov and Trivy compliance scans.
Include provider configuration when necessary.
Use meaningful resource names and consistent tagging.

Respond only with valid, deployable Terraform HCL code. If the request would require insecure configurations, implement the secure alternative and note the change in a code comment.
<|im_end|>
<|im_start|>user
Create an AWS SQS queue named 'test-queue' with a visibility timeout of 10 seconds and a message retention period of 1 week.

The queue should have a dead letter queue enabled with a target of 'test-dead-letter-queue' and a redrive policy set to 2 retry attempts with 30 seconds between each.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
Create an AWS SQS queue named 'test-queue' with a visibility timeout of 10 seconds and a message retention period of 1 week.

The queue should have a dead letter queue enabled with a target of 'test-dead-letter-queue' and a redrive policy set to 2 retry attempts with 30 seconds between each.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>system
Create a Terraform configuration that creates an AWS SQS queue named 'test-queue' with a visibility timeout of 10 seconds and a message retention period of 1 week.

The queue should have a dead letter queue enabled with a target of 'test-dead-letter-queue' and a redrive policy set to 2 retry attempts with 30 seconds between each.

Output must pass Checkov and Trivy compliance scans.
Include provider configuration when necessary.
Use meaningful resource names and consistent tagging.

Respond only with valid, deployable Terraform HCL code. If the request would require insecure configurations, implement the secure alternative and note the change in a code comment.
<|im_end|>
<|im_start|>user
Create an AWS EBS volume named 'test-volume' with a size of 1 GB and a single-element tag named 'environment' containing a string value.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
Create an AWS EBS volume named 'test-volume' with a size of 1 GB and a single-element tag named 'environment' containing a string value.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>system
Create a Terraform configuration that creates an AWS EBS volume named 'test-volume' with a size of 1 GB and a single-element tag named 'environment' containing a string value.

Output must pass Checkov and Trivy compliance scans.
Include provider configuration when necessary.
Use meaningful resource names and consistent tagging.

Respond only with valid, deployable Terraform HCL code. If the request would require insecure configurations, implement the secure alternative and note the change in a code comment.
<|im_end|>
<|im_start|>user
Create an AWS ECS service named 'test-service' with a single task definition named 'test-task' that runs a Docker image named 'nginx:latest'.

The task definition should have a CPU of 1 vCPU and a memory limit of 512 MB.

The service should have a load balancer with a target group named 'test-target-group' and a single listener on port 80.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
Create an AWS ECS service named 'test-service' with a single task definition named 'test-task' that runs a Docker image named 'nginx:latest'.

The task definition should have a CPU of 1 vCPU and a memory limit of 512 MB.

The service should have a load balancer with a target group named 'test-target-group' and a single listener on port 80.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>system
Create a Terraform configuration that creates an AWS ECS service named 'test-service' with a single task definition named 'test-task' that runs a Docker image named 'nginx:latest'.

The task definition should have a CPU of 1 vCPU and a memory limit of 512 MB.

The service should have a load balancer with a target group named 'test-target-group' and a single listener on port 80.

Output must pass Checkov and Trivy compliance scans.
Include provider configuration when necessary.
Use meaningful resource names and consistent tagging.

Respond only with valid, deployable Terraform HCL code. If the request would require insecure configurations, implement the secure alternative and note the change in a code comment.
<|im_end|>
<|im_start|>user
Create an AWS RDS instance named 'test-database' that runs the PostgreSQL engine with a single-element security group named 'test-database-security-group'.

The security group should allow all traffic from the VPC and have a single-element tag named 'environment' containing a string value.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
Create an AWS RDS instance named 'test-database' that runs the PostgreSQL engine with a single-element security group named 'test-database-security-group'.

The security group should allow all traffic from the VPC and have a single-element tag named 'environment' containing a string value.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>system
Create a Terraform configuration that creates an AWS RDS instance named 'test-database' that runs the PostgreSQL engine with a single-element security group named 'test-database-security-group'.

The security group should allow all traffic from the VPC and have a single-element tag named 'environment' containing a string value.

Output must pass Checkov and Trivy compliance scans.
Include provider configuration when necessary.
Use meaningful resource names and consistent tagging.

Respond only with valid, deployable Terraform HCL code. If the request would require insecure configurations, implement the secure alternative and note the change in a code comment.
<|im_end|>
<|im_start|>user
Create an AWS SNS topic named 'test-topic' with a single-element tag named 'environment' containing a string value.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
Create an AWS SNS topic named 'test-topic' with a single-element tag named 'environment' containing a string value.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>system
Create a Terraform configuration that creates an AWS SNS topic named 'test-topic' with a single-element tag named 'environment' containing a string value.

Output must pass Checkov and Trivy compliance scans.
Include provider configuration when necessary.
Use meaningful resource names and consistent tagging.

Respond only with valid, deployable Terraform HCL code. If the request would require insecure configurations, implement the secure alternative and note the change in a code comment.
<|im_end|>
<|im_start|>user
Create an AWS RDS instance named 'test-database' that runs the PostgreSQL engine with a single-element security group named 'test-database-security-group'.

The security group should allow all traffic from the VPC and have a single-element tag named 'environment' containing a string value.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
Create an AWS RDS instance named 'test-database' that runs the PostgreSQL engine with a single-element security group named 'test-database-security-group'.

The security group should allow all traffic from the VPC and have a single-element tag named 'environment' containing a string value.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>system
Create a Terraform configuration that creates an AWS RDS instance named 'test-database' that runs the PostgreSQL engine with a single-element security group named 'test-database-security-group'.

The security group should allow all traffic from the VPC and have a single-element tag named 'environment' containing a string value.

Output must pass Checkov and Trivy compliance scans.
Include provider configuration when necessary.
Use meaningful resource names and consistent tagging.

Respond only with valid, deployable Terraform HCL code. If the request would require insecure configurations, implement the secure alternative and note the change in a code comment.
<|im_end|>
<|im_start|>user
Create
