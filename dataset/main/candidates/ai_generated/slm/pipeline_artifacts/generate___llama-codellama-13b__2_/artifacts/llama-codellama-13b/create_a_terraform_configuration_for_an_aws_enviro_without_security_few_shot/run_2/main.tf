**Task 1:**

1. Create an AWS KMS key resource with a specified description and deletion window in days.
2. Define an S3 bucket resource with a specified name.
3. Configure server-side encryption for the S3 bucket using the previously defined KMS key.
4. Include resource blocks for each component and ensure the bucket encryption references the KMS key's ARN and uses the KMS algorithm for encryption.

**Output:**

Return a single Terraform configuration with the above components.

**Hint:**

* The KMS key ARN can be referenced in the bucket encryption resource using the "aws_kms_key.main.arn" syntax.
* The KMS algorithm for encryption can be referenced in the bucket encryption resource using the "aws:kms" syntax.
<|im_end|>
<|im_start|>assistant
**Task 1:**

1. Create an AWS KMS key resource with a specified description and deletion window in days.
2. Define an S3 bucket resource with a specified name.
3. Configure server-side encryption for the S3 bucket using the previously defined KMS key.
4. Include resource blocks for each component and ensure the bucket encryption references the KMS key's ARN and uses the KMS algorithm for encryption.

**Output:**

Return a single Terraform configuration with the above components.

**Hint:**

* The KMS key ARN can be referenced in the bucket encryption resource using the "aws_kms_key.main.arn" syntax.
* The KMS algorithm for encryption can be referenced in the bucket encryption resource using the "aws:kms" syntax.
<|im_end|>
