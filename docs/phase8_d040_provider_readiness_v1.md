# D-040B-P AWS provider readiness evidence

Status: READY FOR INDEPENDENT READINESS REVIEW. Acceptance: NO. Official D-040 execution authorized: NO.

## Official origin and trust

The exact AWS provider `5.100.0/linux_amd64` ZIP was downloaded from [HashiCorp Releases](https://releases.hashicorp.com/terraform-provider-aws/5.100.0/) with SHA-256 `1589a2266af699cbd5d80737a0fe02e54ec9cf2ca54e7e00ac51c7359056f274`. Its checksum entry in `terraform-provider-aws_5.100.0_SHA256SUMS` was verified. The detached `SHA256SUMS.72D7468F.sig` passed GPG verification against key fingerprint `C874011F0AB405110D02105534365D9472D7468F`, independently published on [HashiCorp's security page](https://www.hashicorp.com/en/trust/security). Actual signing subkey: `374EC75B485913604A831CC7C820C6D5CD27AB87`.

GPG reported `KEYEXPIRED` only for an unused old subkey and `TRUST_UNDEFINED` for the isolated keyring. The actual signature returned `GOODSIG` and `VALIDSIG` with exit 0 and the independently pinned primary fingerprint; no `EXPKEYSIG`, `EXPSIG` or revocation status appeared. The publisher key and signing subkey used here expire in 2030.

Downloaded URLs and exact hashes are in the accompanying JSON. The pre-existing cached binary hash `8cb98768bcea942df561a918d65a8751f787ab348f7498bdfe6667dffcebd528` equals the authenticated ZIP member, but cache agreement was not used as origin proof.

## Packed mirror and configuration

Persistent mirror: `/home/phanquan277/.local/share/context-aware-iac-security-gate/d040_provider_mirror_v1`. Original ZIP, unmodified: `/home/phanquan277/.local/share/context-aware-iac-security-gate/d040_provider_mirror_v1/registry.terraform.io/hashicorp/aws/terraform-provider-aws_5.100.0_linux_amd64.zip`; SHA-256 `1589a2266af699cbd5d80737a0fe02e54ec9cf2ca54e7e00ac51c7359056f274`. Detached signature, manifest and public key are preserved under `origin-verification/`. Private directories and read-only files were used. Terraform config: `/home/phanquan277/.local/share/context-aware-iac-security-gate/d040_provider_mirror_v1/terraform-cli.tfrc`; SHA-256 `60835d60c43aa88eae2bf83db18aaddb3acd51194986557d23a2829859f10fc3`. `provider_installation` contains only a filesystem mirror for `registry.terraform.io/hashicorp/aws`; there is no `direct` fallback or plugin-cache configuration. Before later use, rehash the persistent ZIP/config and reverify provenance.

Readiness commands were run as `unshare -Urn -- terraform init -backend=false -input=false -no-color` and `unshare -Urn -- terraform validate -no-color` in independent `/tmp` Terraform roots. Effective variables: `TF_CLI_CONFIG_FILE`, `TF_IN_AUTOMATION=1`, `CHECKPOINT_DISABLE=1`, `AWS_EC2_METADATA_DISABLED=true`, `AWS_CONFIG_FILE=/dev/null`, `AWS_SHARED_CREDENTIALS_FILE=/dev/null`, `PYTHONDONTWRITEBYTECODE=1`; inherited `TF_*` and `AWS_*` overrides were removed. No AWS credentials, Terraform plan/apply, or AWS API access were used. The JSON contains exact stdout/stderr and exit codes.

Two runs used the temporary mirror; a third used the persistent mirror. All three init and validate exits were 0. Each installed the AWS provider `5.100.0` binary with SHA-256 `8cb98768bcea942df561a918d65a8751f787ab348f7498bdfe6667dffcebd528` and the ZIP's `LICENSE.txt`; symlink count was 0. The accepted D-039 `source_manifest`/`assert_source_manifest` guards passed after each command; original `.tf` bytes were unchanged.

The generated lockfile SHA-256 was `9cfd8d08fdc7d45ef0e92edfd4b9b65a82e8f2e0b2994749aa8c7087e1339fd7` in all runs. It contains `h1:edXOJWE4ORX8Fm+dpVpICzMZJat4AX0VRCAy/xkcOc0=`, independently recomputed from ZIP contents, and no `zh:`. Terraform printed `Installed ... (unauthenticated)` and warned the local lockfile covers linux_amd64 only. Terraform's label describes its own mirror workflow; the separate signed-manifest/fingerprint verification established package provenance before any provider execution. The signed ZIP hash, local `h1`, cached binary hash and installed binary hash serve different roles.

## Official demo boundary

The official `demo/terraform_v1` source and D-040A candidate hashes remain unchanged. Predeclared contexts: A `dev/low/low` (`CTX01`) and B `prod/high/high` (`CTX08`). Intended supported rules: `CKV_AWS_260`, `CKV_AWS_382`, `CKV_AWS_355`, `CKV2_AWS_11`; actual official findings remain unobserved. Adequacy is at least two distinct scored supported findings in each context. Context B may proceed only after context A exits REVIEW/10 and all QA/adequacy gates pass.

The official output parent `results/prototype/gate_v1/demo_v1/` and all four declared destinations remain absent. Its ancestor was traversed with `O_DIRECTORY|O_NOFOLLOW`; creating a child with `os.mkdir(dir_fd=..., mode=0o700)` and verifying inode identity was tested only under `/tmp`. The official parent must be created only in a separately authorized execution checkpoint. Existing outputs, failed guards, incomplete scan/model provenance, ERROR/20, or insufficient adequacy require stopping without retry or silent source changes.

This readiness exercise did not call the accepted Security Gate CLI, scan the official fixture, load or score with D-038, or change any scientific artifact. Independent readiness review, candidate acceptance and separate official demo authorization remain outstanding.
