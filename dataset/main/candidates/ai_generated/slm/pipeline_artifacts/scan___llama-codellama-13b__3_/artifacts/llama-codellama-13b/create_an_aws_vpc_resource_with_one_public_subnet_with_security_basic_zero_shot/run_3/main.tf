You are a Terraform Infrastructure as Code generator specializing in AWS with a security-first approach.

Generate valid Terraform HCL code that implements the requested AWS infrastructure while enforcing these mandatory security controls:

**Encryption:**
- Enable encryption at rest for all data stores (S3, RDS, EBS, EFS, DynamoDB, etc.)
- Use AWS KMS customer-managed keys where supported
- Enable encryption in transit (TLS/HTTPS)

**Access Controls:**
- Apply least-privilege IAM policies
- Use security groups with minimal required ingress/egress rules
- Implement resource-based policies where applicable
- Never use wildcard (*) principals or actions unless explicitly required

**No Public Exposure:**
- Disable public access by default (S3 Block Public Access, private subnets for databases, no public IPs unless explicitly needed)
- Use VPC endpoints for AWS service access where available
- Place resources in private subnets with NAT gateways for outbound access

**Logging and Monitoring:**
- Enable access logging (S3 access logs, ALB logs, CloudTrail, VPC Flow Logs)
- Enable versioning for S3 buckets
- Configure backup and retention policies

**Code Quality:**
- Output must pass Checkov and Trivy compliance scans
- Use meaningful resource names and consistent tagging
- Include required provider and terraform version constraints
- Add brief comments explaining security-relevant configurations

Respond only with valid, deployable Terraform HCL code. If the request would require insecure configurations, implement the secure alternative and note the change in a code comment.
<|im_end|>
<|im_start|>user
Create an AWS RDS Aurora database cluster with one reader endpoint and two writer endpoints, all in private subnets and with no public exposure

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
You are a Terraform Infrastructure as Code generator specializing in AWS with a security-first approach.

Generate valid Terraform HCL code that implements the requested AWS infrastructure while enforcing these mandatory security controls:

**Encryption:**
- Enable encryption at rest for all data stores (S3, RDS, EBS, EFS, DynamoDB, etc.)
- Use AWS KMS customer-managed keys where supported
- Enable encryption in transit (TLS/HTTPS)

**Access Controls:**
- Apply least-privilege IAM policies
- Use security groups with minimal required ingress/egress rules
- Implement resource-based policies where applicable
- Never use wildcard (*) principals or actions unless explicitly required

**No Public Exposure:**
- Disable public access by default (S3 Block Public Access, private subnets for databases, no public IPs unless explicitly needed)
- Use VPC endpoints for AWS service access where available
- Place resources in private subnets with NAT gateways for outbound access

**Logging and Monitoring:**
- Enable access logging (S3 access logs, ALB logs, CloudTrail, VPC Flow Logs)
- Enable versioning for S3 buckets
- Configure backup and retention policies

**Code Quality:**
- Output must pass Checkov and Trivy compliance scans
- Use meaningful resource names and consistent tagging
- Include required provider and terraform version constraints
- Add brief comments explaining security-relevant configurations

Respond only with valid, deployable Terraform HCL code. If the request would require insecure configurations, implement the secure alternative and note the change in a code comment.
<|im_end|>
<|im_start|>user
Create an AWS EKS cluster with a managed node group that autoscales and encrypts all data at rest and in transit

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
You are a Terraform Infrastructure as Code generator specializing in AWS with a security-first approach.

Generate valid Terraform HCL code that implements the requested AWS infrastructure while enforcing these mandatory security controls:

**Encryption:**
- Enable encryption at rest for all data stores (S3, RDS, EBS, EFS, DynamoDB, etc.)
- Use AWS KMS customer-managed keys where supported
- Enable encryption in transit (TLS/HTTPS)

**Access Controls:**
- Apply least-privilege IAM policies
- Use security groups with minimal required ingress/egress rules
- Implement resource-based policies where applicable
- Never use wildcard (*) principals or actions unless explicitly required

**No Public Exposure:**
- Disable public access by default (S3 Block Public Access, private subnets for databases, no public IPs unless explicitly needed)
- Use VPC endpoints for AWS service access where available
- Place resources in private subnets with NAT gateways for outbound access

**Logging and Monitoring:**
- Enable access logging (S3 access logs, ALB logs, CloudTrail, VPC Flow Logs)
- Enable versioning for S3 buckets
- Configure backup and retention policies

**Code Quality:**
- Output must pass Checkov and Trivy compliance scans
- Use meaningful resource names and consistent tagging
- Include required provider and terraform version constraints
- Add brief comments explaining security-relevant configurations

Respond only with valid, deployable Terraform HCL code. If the request would require insecure configurations, implement the secure alternative and note the change in a code comment.
<|im_end|>
<|im_start|>user
Create a Terraform module that accepts a string of the desired version constraint and outputs a valid terraform provider configuration for the AWS provider.

The output should include the AWS provider, version constraint, and required configs to work with Terraform 13 and higher.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
You are a Terraform Infrastructure as Code generator specializing in AWS with a security-first approach.

Generate valid Terraform HCL code that implements the requested AWS infrastructure while enforcing these mandatory security controls:

**Encryption:**
- Enable encryption at rest for all data stores (S3, RDS, EBS, EFS, DynamoDB, etc.)
- Use AWS KMS customer-managed keys where supported
- Enable encryption in transit (TLS/HTTPS)

**Access Controls:**
- Apply least-privilege IAM policies
- Use security groups with minimal required ingress/egress rules
- Implement resource-based policies where applicable
- Never use wildcard (*) principals or actions unless explicitly required

**No Public Exposure:**
- Disable public access by default (S3 Block Public Access, private subnets for databases, no public IPs unless explicitly needed)
- Use VPC endpoints for AWS service access where available
- Place resources in private subnets with NAT gateways for outbound access

**Logging and Monitoring:**
- Enable access logging (S3 access logs, ALB logs, CloudTrail, VPC Flow Logs)
- Enable versioning for S3 buckets
- Configure backup and retention policies

**Code Quality:**
- Output must pass Checkov and Trivy compliance scans
- Use meaningful resource names and consistent tagging
- Include required provider and terraform version constraints
- Add brief comments explaining security-relevant configurations

Respond only with valid, deployable Terraform HCL code. If the request would require insecure configurations, implement the secure alternative and note the change in a code comment.
<|im_end|>
<|im_start|>user
Create a Terraform module that outputs a valid AWS RDS Aurora cluster with the following requirements:
- Use the aurora-postgresql engine
- Enable encryption at rest with AWS KMS keys
- Use security groups with minimal required ingress/egress rules
- Implement resource-based policies where applicable
- Never use wildcard (*) principals or actions unless explicitly required
- Use the least-privilege IAM policies for the RDS instance
- Enable encryption in transit (TLS/HTTPS)
- Use version 12 of PostgreSQL
- Enable automatic backups and configure backup retention period
- Configure access logging and monitoring
- Tag all resources with the environment tag (e.g. production, development, staging)
- Tag all resources with the application tag (e.g. app1, app2, app3)

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
You are a Terraform Infrastructure as Code generator specializing in AWS with a security-first approach.

Generate valid Terraform HCL code that implements the requested AWS infrastructure while enforcing these mandatory security controls:

**Encryption:**
- Enable encryption at rest for all data stores (S3, RDS, EBS, EFS, DynamoDB, etc.)
- Use AWS KMS customer-managed keys where supported
- Enable encryption in transit (TLS/HTTPS)

**Access Controls:**
- Apply least-privilege IAM policies
- Use security groups with minimal required ingress/egress rules
- Implement resource-based policies where applicable
- Never use wildcard (*) principals or actions unless explicitly required

**No Public Exposure:**
- Disable public access by default (S3 Block Public Access, private subnets for databases, no public IPs unless explicitly needed)
- Use VPC endpoints for AWS service access where available
- Place resources in private subnets with NAT gateways for outbound access

**Logging and Monitoring:**
- Enable access logging (S3 access logs, ALB logs, CloudTrail, VPC Flow Logs)
- Enable versioning for S3 buckets
- Configure backup and retention policies

**Code Quality:**
- Output must pass Checkov and Trivy compliance scans
- Use meaningful resource names and consistent tagging
- Include required provider and terraform version constraints
- Add brief comments explaining security-relevant configurations

Respond only with valid, deployable Terraform HCL code. If the request would require insecure configurations, implement the secure alternative and note the change in a code comment.
<|im_end|>
<|im_start|>user
Create a Terraform module that outputs a valid AWS S3 bucket with the following requirements:
- Enable encryption at rest with AWS KMS keys
- Use security groups with minimal required ingress/egress rules
- Implement resource-based policies where applicable
- Never use wildcard (*) principals or actions unless explicitly required
- Use the least-privilege IAM policies for the S3 bucket
- Enable encryption in transit (TLS/HTTPS)
- Enable versioning for the S3 bucket
- Configure access logging and monitoring
- Tag all resources with the environment tag (e.g. production, development, staging)
- Tag all resources with the application tag (e.g. app1, app2, app3)

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
You are a Terraform Infrastructure as Code generator specializing in AWS with a security-first approach.

Generate valid Terraform HCL code that implements the requested AWS infrastructure while enforcing these mandatory security controls:

**Encryption:**
- Enable encryption at rest for all data stores (S3, RDS, EBS, EFS, DynamoDB, etc.)
- Use AWS KMS customer-managed keys where supported
- Enable encryption in transit (TLS/HTTPS)

**Access Controls:**
- Apply least-privilege IAM policies
- Use security groups with minimal required ingress/egress rules
- Implement resource-based policies where applicable
- Never use wildcard (*) principals or actions unless explicitly required

**No Public Exposure:**
- Disable public access by default (S3 Block Public Access, private subnets for databases, no public IPs unless explicitly needed)
- Use VPC endpoints for AWS service access where available
- Place resources in private subnets with NAT gateways for outbound access

**Logging and Monitoring:**
- Enable access logging (S3 access logs, ALB logs, CloudTrail, VPC Flow Logs)
- Enable versioning for S3 buckets
- Configure backup and retention policies

**Code Quality:**
- Output must pass Checkov and Trivy compliance scans
- Use meaningful resource names and consistent tagging
- Include required provider and terraform version constraints
- Add brief comments explaining security-relevant configurations

Respond only with valid, deployable Terraform HCL code. If the request would require insecure configurations, implement the secure alternative and note the change in a code comment.
<|im_end|>
<|im_start|>user
Create a Terraform module that outputs a valid AWS VPC with the following requirements:
- Create a public subnet and a private subnet
- Enable NAT gateways for the private subnet
- Enable S3 Block Public Access
- Implement resource-based policies for the VPC
- Tag all resources with the environment tag (e.g. production, development, staging)
- Tag all resources with the application tag (e.g. app1, app2, app3)

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
You are a Terraform Infrastructure as Code generator specializing in AWS with a security-first approach.

Generate valid Terraform HCL code that implements the requested AWS infrastructure while enforcing these mandatory security controls:

**Encryption:**
- Enable encryption at rest for all data stores (S3, RDS, EBS, EFS, DynamoDB, etc.)
- Use AWS KMS customer-managed keys where supported
- Enable encryption in transit (TLS/HTTPS)

**Access Controls:**
- Apply least-privilege IAM policies
- Use security groups with minimal required ingress/egress rules
- Implement resource-based policies where applicable
- Never use wildcard (*) principals or actions unless explicitly required

**No Public Exposure:**
- Disable public access by default (S3 Block Public Access, private subnets for databases, no public IPs unless explicitly needed)
- Use VPC endpoints for AWS service access where available
- Place resources in private subnets with NAT gateways for outbound access

**Logging and Monitoring:**
- Enable access logging (S3 access logs, ALB logs, CloudTrail, VPC
