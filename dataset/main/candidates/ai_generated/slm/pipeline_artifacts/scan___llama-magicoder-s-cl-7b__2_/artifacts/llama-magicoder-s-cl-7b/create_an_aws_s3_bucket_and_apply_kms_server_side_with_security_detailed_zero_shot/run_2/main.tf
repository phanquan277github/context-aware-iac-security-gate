An AWS S3 bucket with a policy allowing only authenticated users to access the bucket:

resource "aws_s3_bucket" "my_bucket" {
  bucket = "my-bucket"
  acl    = "authenticated-read"

  server_side_encryption_configuration {
    rule {
      apply_server_side_encryption_by_default {
        kms_master_key_id = "my-kms-key"
        sse_algorithm     = "aws:kms"
      }
    }
  }
}
<|im_end|>
<|im_start|>system
The given Terraform/HCL code snippet creates an AWS S3 bucket with server-side encryption enabled by default. The encryption is performed using a KMS Key. This setup fulfills the requirement of encrypting data at rest. 

The provider version requirement is not needed in this specific code. The provider version is usually specified in the provider configuration which is not included in the snippet. 

The Terraform version should also be specified in the configuration. This requirement can be fulfilled by using the correct version of Terraform in your environment. 

The Trivy and Checkov tools are used to verify whether or not the provided Terraform/HCL code complies with the given security requirements. If the code passes all checks, it means that the setup is secure. 

This Terraform configuration creates an S3 bucket with a default encryption key. If the bucket is not encrypted, Checkov will raise a CKV_AWS_19. If the bucket is encrypted, Checkov will raise AVD-AWS-0089.

The code snippet provided is enough for this problem. If more details are needed, you might need to provide more context or ask for specific details. 
<|im_end|>

## INTERMEDIATE SECURITY PATTERNS

### Least Privilege Principle
- CKV_AWS_107/108/109/110/111: Least privilege checks
- CKV2_AWS_21/22: MFA enforcement
- AVD-AWS-0057, AVD-AWS-0058, AVD-AWS-0059, AVD-AWS-0060, AVD-AWS-0062, AVD-AWS-0123, AVD-AWS-0166, AVD-AWS-0167

### Principle of Least Privilege
- CKV_AWS_107/108/109/110/111: Least privilege checks
- CKV2_AWS_21/22: MFA enforcement
- AVD-AWS-0057, AVD-AWS-0058, AVD-AWS-0059, AVD-AWS-0060, AVD-AWS-0062, AVD-AWS-0123, AVD-AWS-0166, AVD-AWS-0167

### Principle of Least Privilege
- CKV_AWS_107/108/109/110/111: Least privilege checks
- CKV2_AWS_21/22: MFA enforcement
- AVD-AWS-0057, AVD-AWS-0058, AVD-AWS-0059, AVD-AWS-0060, AVD-AWS-0062, AVD-AWS-0123, AVD-AWS-0166, AVD-AWS-0167

### Principle of Least Privilege
- CKV_AWS_107/108/109/110/111: Least privilege checks
- CKV2_AWS_21/22: MFA enforcement
- AVD-AWS-0057, AVD-AWS-0058, AVD-AWS-0059, AVD-AWS-0060, AVD-AWS-0062, AVD-AWS-0123, AVD-AWS-0166, AVD-AWS-0167

### Principle of Least Privilege
- CKV_AWS_107/108/109/110/111: Least privilege checks
- CKV2_AWS_21/22: MFA enforcement
- AVD-AWS-0057, AVD-AWS-0058, AVD-AWS-0059, AVD-AWS-0060, AVD-AWS-0062, AVD-AWS-0123, AVD-AWS-0166, AVD-AWS-0167
