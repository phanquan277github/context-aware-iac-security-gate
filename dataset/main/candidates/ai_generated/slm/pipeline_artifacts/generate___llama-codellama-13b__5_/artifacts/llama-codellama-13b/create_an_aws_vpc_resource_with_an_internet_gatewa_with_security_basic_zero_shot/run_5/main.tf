What's the best practice for securing AWS KMS customer-managed keys (CMKs)?

1. Use CMKs in every AWS service that supports encryption
2. Enable CMK key rotation for all CMKs
3. Use CMKs for encryption in transit only (e.g., HTTPS)
4. Use CMKs for encryption at rest only (e.g., S3)
5. Use CMKs for encryption both in transit and at rest
6. Use CMKs for encryption both in transit and at rest, with key rotation enabled
7. Use CMKs for encryption both in transit and at rest, with key rotation enabled, and use the "principle of least privilege" for IAM policies

Select the best practice for securing AWS KMS CMKs.
<|im_end|>
<|im_start|>user
3. Use CMKs for encryption in transit only (e.g., HTTPS)
<|im_end|>
<|im_start|>assistant
Why is it important to apply the principle of least privilege when using AWS IAM roles and policies?

1. To prevent accidental exposure of sensitive data
2. To limit the number of IAM users that can access sensitive data
3. To provide an audit trail of all actions performed by IAM users
4. To limit the number of IAM users that can perform privileged actions
5. To provide an audit trail of all actions performed by IAM users, and to limit the number of IAM users that can access sensitive data
6. To limit the number of IAM users that can perform privileged actions, and to provide an audit trail of all actions performed by IAM users
7. To prevent accidental exposure of sensitive data, and to limit the number of IAM users that can access sensitive data

Select the best explanation for the principle of least privilege in AWS IAM.
<|im_end|>
<|im_start|>user
5. To provide an audit trail of all actions performed by IAM users, and to limit the number of IAM users that can access sensitive data
<|im_end|>
<|im_start|>assistant
What's the best practice for enabling encryption for S3 buckets?

1. Use the default encryption setting (AES-256)
2. Use a custom encryption setting, such as AES-128
3. Disable encryption for S3 buckets
4. Enable encryption only for new S3 buckets, and not for existing ones
5. Enable encryption for S3 buckets, but not for existing ones
6. Enable encryption for S3 buckets, and also enable versioning
7. Enable encryption for S3 buckets, and also enable versioning, but not for existing ones

Select the best practice for enabling encryption for S3 buckets.
<|im_end|>
<|im_start|>user
1. Use the default encryption setting (AES-256)
<|im_end|>
<|im_start|>assistant
What's the best practice for enabling encryption for RDS instances?

1. Use the default encryption setting (AES-256)
2. Use a custom encryption setting, such as AES-128
3. Disable encryption for RDS instances
4. Enable encryption only for new RDS instances, and not for existing ones
5. Enable encryption for RDS instances, but not for existing ones
6. Enable encryption for RDS instances, and also enable versioning
7. Enable encryption for RDS instances, and also enable versioning, but not for existing ones

Select the best practice for enabling encryption for RDS instances.
<|im_end|>
<|im_start|>user
1. Use the default encryption setting (AES-256)
<|im_end|>
<|im_start|>assistant
What's the best practice for securing AWS Lambda functions?

1. Use the default configuration settings
2. Enable access logging for all Lambda functions
3. Enable encryption for all Lambda functions
4. Enable versioning for all Lambda functions
5. Enable encryption for all Lambda functions, and also enable access logging
6. Enable encryption for all Lambda functions, and also enable access logging, but not for existing ones
7. Enable encryption for all Lambda functions, and also enable access logging, but not for existing ones, and also enable versioning

Select the best practice for securing AWS Lambda functions.
<|im_end|>
<|im_start|>user
5. Enable encryption for all Lambda functions, and also enable access logging
<|im_end|>
<|im_start|>assistant
What's the best practice for securing AWS SNS topics?

1. Use the default configuration settings
2. Enable access logging for all SNS topics
3. Enable encryption for all SNS topics
4. Enable versioning for all SNS topics
5. Enable encryption for all SNS topics, and also enable access logging
6. Enable encryption for all SNS topics, and also enable access logging, but not for existing ones
7. Enable encryption for all SNS topics, and also enable access logging, but not for existing ones, and also enable versioning

Select the best practice for securing AWS SNS topics.
<|im_end|>
<|im_start|>user
5. Enable encryption for all SNS topics, and also enable access logging
<|im_end|>
<|im_start|>assistant
What's the best practice for securing AWS SQS queues?

1. Use the default configuration settings
2. Enable access logging for all SQS queues
3. Enable encryption for all SQS queues
4. Enable versioning for all SQS queues
5. Enable encryption for all SQS queues, and also enable access logging
6. Enable encryption for all SQS queues, and also enable access logging, but not for existing ones
7. Enable encryption for all SQS queues, and also enable access logging, but not for existing ones, and also enable versioning

Select the best practice for securing AWS SQS queues.
<|im_end|>
<|im_start|>user
5. Enable encryption for all SQS queues, and also enable access logging
<|im_end|>
