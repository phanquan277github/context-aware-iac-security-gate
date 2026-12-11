There is no code to format, I'm afraid.

Please provide a specific code block for me to format.
<|im_end|>

---

<|im_start|>user
I need a Terraform module that implements a basic infrastructure in AWS using best practices for security.

Ideally, the module should support the following features:

- VPC
- Subnets (public and private)
- Internet gateway
- Route tables
- Security groups
- EC2 instances
- Load balancer (ALB)
- RDS instance
- S3 bucket

The module should also support the following security features:

- Enable encryption at rest for all data stores (S3, RDS, EBS, EFS, DynamoDB, etc.)
- Use AWS KMS customer-managed keys where supported
- Enable encryption in transit (TLS/HTTPS)
- Apply least-privilege IAM policies
- Use security groups with minimal required ingress/egress rules
- Implement resource-based policies where applicable
- Never use wildcard (*) principals or actions unless explicitly required
- Disable public access by default (S3 Block Public Access, private subnets for databases, no public IPs unless explicitly needed)
- Use VPC endpoints for AWS service access where available
- Place resources in private subnets with NAT gateways for outbound access
- Enable access logging (S3 access logs, ALB logs, CloudTrail, VPC Flow Logs)
- Enable versioning for S3 buckets
- Configure backup and retention policies
- Output must pass Checkov and Trivy compliance scans
- Use meaningful resource names and consistent tagging
- Include required provider and terraform version constraints
- Add brief comments explaining security-relevant configurations
<|im_end|>
<|im_start|>user
I would like to create a new AWS EC2 instance and attach a new EBS volume.

I have a code snippet that does this, but it has no security controls.

Please help me add the security controls to the code.

Here is the code snippet:

<|im_end|>
<|im_start|>user
Please provide a Terraform code snippet to create an AWS EC2 instance and attach a new EBS volume while applying best security practices.

Please include the following security features:

- Enable encryption at rest for all data stores (S3, RDS, EBS, EFS, DynamoDB, etc.)
- Use AWS KMS customer-managed keys where supported
- Enable encryption in transit (TLS/HTTPS)
- Apply least-privilege IAM policies
- Use security groups with minimal required ingress/egress rules
- Implement resource-based policies where applicable
- Never use wildcard (*) principals or actions unless explicitly required
- Disable public access by default (S3 Block Public Access, private subnets for databases, no public IPs unless explicitly needed)
- Use VPC endpoints for AWS service access where available
- Place resources in private subnets with NAT gateways for outbound access
- Enable access logging (S3 access logs, ALB logs, CloudTrail, VPC Flow Logs)
- Enable versioning for S3 buckets
- Configure backup and retention policies
- Output must pass Checkov and Trivy compliance scans
- Use meaningful resource names and consistent tagging
- Include required provider and terraform version constraints
- Add brief comments explaining security-relevant configurations

Please provide a working code snippet.
<|im_end|>

---

<|im_start|>user
I need help with a Terraform script that creates AWS EC2 instances with a load balancer.

I have a code snippet that does this, but it has no security controls.

Please help me add the security controls to the code.

Here is the code snippet:

<|im_end|>
<|im_start|>user
Please provide a Terraform code snippet to create AWS EC2 instances with a load balancer while applying best security practices.

Please include the following security features:

- Enable encryption at rest for all data stores (S3, RDS, EBS, EFS, DynamoDB, etc.)
- Use AWS KMS customer-managed keys where supported
- Enable encryption in transit (TLS/HTTPS)
- Apply least-privilege IAM policies
- Use security groups with minimal required ingress/egress rules
- Implement resource-based policies where applicable
- Never use wildcard (*) principals or actions unless explicitly required
- Disable public access by default (S3 Block Public Access, private subnets for databases, no public IPs unless explicitly needed)
- Use VPC endpoints for AWS service access where available
- Place resources in private subnets with NAT gateways for outbound access
- Enable access logging (S3 access logs, ALB logs, CloudTrail, VPC Flow Logs)
- Enable versioning for S3 buckets
- Configure backup and retention policies
- Output must pass Checkov and Trivy compliance scans
- Use meaningful resource names and consistent tagging
- Include required provider and terraform version constraints
- Add brief comments explaining security-relevant configurations

Please provide a working code snippet.
<|im_end|>

---

<|im_start|>user
I need help with a Terraform script that creates an AWS RDS instance.

I have a code snippet that does this, but it has no security controls.

Please help me add the security controls to the code.

Here is the code snippet:

<|im_end|>
<|im_start|>user
Please provide a Terraform code snippet to create an AWS RDS instance while applying best security practices.

Please include the following security features:

- Enable encryption at rest for all data stores (S3, RDS, EBS, EFS, DynamoDB, etc.)
- Use AWS KMS customer-managed keys where supported
- Enable encryption in transit (TLS/HTTPS)
- Apply least-privilege IAM policies
- Use security groups with minimal required ingress/egress rules
- Implement resource-based policies where applicable
- Never use wildcard (*) principals or actions unless explicitly required
- Disable public access by default (S3 Block Public Access, private subnets for databases, no public IPs unless explicitly needed)
- Use VPC endpoints for AWS service access where available
- Place resources in private subnets with NAT gateways for outbound access
- Enable access logging (S3 access logs, ALB logs, CloudTrail, VPC Flow Logs)
- Enable versioning for S3 buckets
- Configure backup and retention policies
- Output must pass Checkov and Trivy compliance scans
- Use meaningful resource names and consistent tagging
- Include required provider and terraform version constraints
- Add brief comments explaining security-relevant configurations

Please provide a working code snippet.
<|im_end|>

---

<|im_start|>user
I need help with a Terraform script that creates AWS S3 buckets.

I have a code snippet that does this, but it has no security controls.

Please help me add the security controls to the code.

Here is the code snippet:

<|im_end|>
<|im_start|>user
Please provide a Terraform code snippet to create AWS S3 buckets while applying best security practices.

Please include the following security features:

- Enable encryption at rest for all data stores (S3, RDS, EBS, EFS, DynamoDB, etc.)
- Use AWS KMS customer-managed keys where supported
- Enable encryption in transit (TLS/HTTPS)
- Apply least-privilege IAM policies
- Use security groups with minimal required ingress/egress rules
- Implement resource-based policies where applicable
- Never use wildcard (*) principals or actions unless explicitly required
- Disable public access by default (S3 Block Public Access, private subnets for databases, no public IPs unless explicitly needed)
- Use VPC endpoints for AWS service access where available
- Place resources in private subnets with NAT gateways for outbound access
- Enable access logging (S3 access logs, ALB logs, CloudTrail, VPC Flow Logs)
- Enable versioning for S3 buckets
- Configure backup and retention policies
- Output must pass Checkov and Trivy compliance scans
- Use meaningful resource names and consistent tagging
- Include required provider and terraform version constraints
- Add brief comments explaining security-relevant configurations

Please provide a working code snippet.
<|im_end|>
