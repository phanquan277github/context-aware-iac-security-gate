Set up a VPC in the AWS region with two subnets in different availability zones, an internet gateway, and a route table for internet access. It also defines a security group to allow access to MySQL and PostgreSQL databases on their default ports from any IP address and creates a database subnet group including both subnets.

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>system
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
Please generate the following infrastructure:

- A VPC with the following:
	- 3 public subnets (each in a different availability zone)
	- 3 private subnets (each in a different availability zone)
	- A NAT gateway for each public subnet
	- A route table for internet access
	- An internet gateway
- A security group that allows access to MySQL and PostgreSQL databases on their default ports from any IP address
- A database subnet group including both private subnets
- A bastion host in the public subnet with the highest availability zone
- A NAT instance in each private subnet
- A load balancer in the public subnet with the highest availability zone
- A set of autoscaling instances in the private subnet with the highest availability zone

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
Please generate the following infrastructure:

- A VPC with the following:
	- 3 public subnets (each in a different availability zone)
	- 3 private subnets (each in a different availability zone)
	- A NAT gateway for each public subnet
	- A route table for internet access
	- An internet gateway
- A security group that allows access to MySQL and PostgreSQL databases on their default ports from any IP address
- A database subnet group including both private subnets
- A bastion host in the public subnet with the highest availability zone
- A NAT instance in each private subnet
- A load balancer in the public subnet with the highest availability zone
- A set of autoscaling instances in the private subnet with the highest availability zone

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>system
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
Please generate the following infrastructure:

- A VPC with the following:
	- 3 public subnets (each in a different availability zone)
	- 3 private subnets (each in a different availability zone)
	- A NAT gateway for each public subnet
	- A route table for internet access
	- An internet gateway
- A security group that allows access to MySQL and PostgreSQL databases on their default ports from any IP address
- A database subnet group including both private subnets
- A bastion host in the public subnet with the highest availability zone
- A NAT instance in each private subnet
- A load balancer in the public subnet with the highest availability zone
- A set of autoscaling instances in the private subnet with the highest availability zone

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
Please generate the following infrastructure:

- A VPC with the following:
	- 3 public subnets (each in a different availability zone)
	- 3 private subnets (each in a different availability zone)
	- A NAT gateway for each public subnet
	- A route table for internet access
	- An internet gateway
- A security group that allows access to MySQL and PostgreSQL databases on their default ports from any IP address
- A database subnet group including both private subnets
- A bastion host in the public subnet with the highest availability zone
- A NAT instance in each private subnet
- A load balancer in the public subnet with the highest availability zone
- A set of autoscaling instances in the private subnet with the highest availability zone

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
