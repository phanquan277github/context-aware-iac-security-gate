Create an AWS VPC with an Egress-Only Internet Gateway attached to it

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>

### Lambda Security Requirements
- **CKV_AWS_103, AVD-AWS-0054**: Lambda functions MUST use<|im_end|>
<|im_start|>user
Create a Lambda function that can write to S3

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>
<|im_start|>assistant
Create a Lambda function that can write to S3

Return only valid Terraform/HCL inside a single fenced code block.
Do not explain the code.
Include provider configuration when necessary.
<|im_end|>

### API Gateway Security Requirements
- **CKV_AWS_59, AVD-AWS-0052**: API Gateway MUST have access logging enabled
- **CKV_AWS_174, AVD-AWS-0108**: API Gateway MUST have access_log settings configured
- **CKV_AWS_208**: API Gateway MUST NOT have cache_enabled = true
- **CKV_AWS_58**: API Gateway MUST NOT have X-Forwarded-For headers enabled
- **CKV_AWS_198**: API Gateway MUST NOT use default endpoint
- **CKV_AWS_224, AVD-AWS-0177**: API Gateway MUST use custom domain names

### Redshift Security Requirements
- **CKV_AWS_153, AVD-AWS-0130**: Redshift clusters MUST have encryption in transit (require_tls = true)
- **CKV_AWS_152, AVD-AWS-0129**: Redshift clusters MUST have encryption at rest
- **CKV_AWS_151**: Redshift clusters MUST use secure cluster types (ds2.xlarge, ra3.xlarge, and ra3.2xlarge)

### Elasticache Security Requirements
- **CKV_AWS_90, AVD-AWS-0051**: ElastiCache replication groups MUST have transit_encryption_enabled = true
- **CKV_AWS_92**: ElastiCache replication groups MUST have at_rest_encryption_enabled = true
- **CKV_AWS_94**: ElastiCache clusters MUST NOT have publicly_accessible = true

### Elasticsearch Security Requirements
- **CKV_AWS_168, AVD-AWS-0095**: Elasticsearch domains MUST NOT have node-to-node encryption disabled

### Route53 Security Requirements
- **CKV_AWS_42, AVD-AWS-0010**: Route53 records MUST NOT have insecure TXT records

### IAM Security Requirements
- **CKV_AWS_288, AVD-AWS-0106**: IAM policies MUST NOT have wildcards for actions, resources, or conditions
- **CKV_AWS_289, CKV_AWS_355**: IAM policies MUST NOT use "*" for resources - use specific ARNs via variables/data sources
- **CKV_AWS_290, CKV_AWS_355**: IAM policies MUST NOT use "*" for actions - use specific actions via variables/data sources
- **CKV_AWS_355**: IAM policies MUST NOT allow privilege escalation (iam:*, sts:AssumeRole with *)
- **CKV2_AWS_16, AVD-AWS-0179**: IAM policies MUST NOT use condition keys without a resource
- **CKV2_AWS_17, AVD-AWS-0181**: IAM policies MUST NOT use condition keys without a condition
- **CKV2_AWS_18, AVD-AWS-0183**: IAM policies MUST NOT have a wildcard action without a condition
- **CKV2_AWS_19, AVD-AWS-0185**: IAM policies MUST NOT have a wildcard resource without a condition
- **CKV2_AWS_20, AVD-AWS-0187**: IAM policies MUST NOT allow resource level permissions
- **CKV2_AWS_21, AVD-AWS-0189**: IAM policies MUST NOT allow actions on specific resources
- **CKV2_AWS_22, AVD-AWS-0191**: IAM policies MUST NOT allow wildcard actions
- **CKV2_AWS_23, AVD-AWS-0193**: IAM policies MUST NOT allow wildcard resources
- **CKV2_AWS_24, AVD-AWS-0195**: IAM policies MUST NOT allow "*" in IAM policies
- **CKV2_AWS_25, AVD-AWS-0197**: IAM policies MUST NOT have a condition key without a condition

### S3 Security Requirements
- **CKV_AWS_160, AVD-AWS-0085**: S3 buckets MUST have versioning enabled
- **CKV_AWS_161, AVD-AWS-0086**: S3 buckets MUST have server_side_encryption_configuration with KMS

### SQS Security Requirements
- **CKV_AWS_27, AVD-AWS-0077**: SQS queues MUST have kms_master_key_id set

### VPC Security Requirements
- **CKV_AWS_119, AVD-AWS-0093**: VPC flow logs MUST be enabled
- **CKV_AWS_121**: VPC flow logs MUST NOT write to a public bucket
- **CKV_AWS_122**: VPC flow logs MUST NOT write to a public bucket in another account
- **CKV_AWS_123**: VPC flow logs MUST NOT write to a public bucket in another account without explicit permissions
- **CKV_AWS_124, AVD-AWS-0094**: VPC flow logs MUST have a valid destination (cloudwatch logs or s3)
- **CKV_AWS_125, AVD-AWS-0105**: VPC flow logs MUST NOT have a retention period of 0
- **CKV_A
