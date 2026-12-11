# D-040A — Operational Security Gate Demo Candidate and Preflight Plan v1

## Status and scope

CANDIDATE FOR INDEPENDENT D-040B PREFLIGHT REVIEW. Đây là preparation/design,
không phải acceptance fixture chính thức, không phải D-040 execution và không
ủy quyền gọi model. Project Execution Phase: PHASE 8 — PROTOTYPE + THESIS + DEFENSE.
D-039 đã ACCEPTED/FROZEN; D-038 là deployment model operational-only.
D-030/D-033/D-036 vẫn là authority cho scientific evaluation/inference/interpretation.

Không sửa accepted implementation/model/policy/research data/governance; không gọi
predict/score/fit, không chạy CLI trên fixture, không plan/apply, không credentials,
không cài/download dependency, không tạo official results, không stage/commit/push/clean.

## Independently authored fixture

Root `demo/terraform_v1/` tuân theo frozen D-037D demo path; đường dẫn
`dataset/prototype/...` trong D-040A chỉ là gợi ý. Hai file mới được tác giả hóa
độc lập từ control semantics, không copy benchmark/corpus và không chọn theo
RF preview. Không nhãn/targets/account IDs/secrets/remote modules/data sources.
Root module gồm VPC, security group, hai standalone network rules và một IAM
policy có một literal statement. SG tham chiếu VPC; rules tham chiếu SG. Không
trộn inline và standalone SG rules. Không aws_flow_log được khai báo.
Terraform này chỉ dùng validation/static scan; tuyệt đối không deploy.

| Source | Bytes | SHA-256 |
|---|---:|---|
| `demo/terraform_v1/main.tf` | 1876 | `fe4a61a44e09844d8bee39f550495106adf6faa98fa4d82419ed40821751debd` |
| `demo/terraform_v1/versions.tf` | 452 | `598144bb68416e282f0afb74a279f25f3ea53c1e9ad9ea12825c5a919556c2d3` |

Candidate artifact_id: `3179f875ccff2ef4ae11de12626e02b4966cf16b472a6fc6f45ff688f0358481`.
Tính bằng accepted `artifact_id()` và implementation độc lập: SHA-256 bắt đầu
bằng bytes `phase8-artifact-v1\0`, paths `.tf` relative POSIX sort lexical;
mỗi path UTF-8 và file bytes có length 8-byte big-endian trước bytes.
Source manifest chỉ gồm `main.tf`, `versions.tf`; không có `.tf.json`, symlinks,
`.terraform/` hoặc copied lockfile. Không thay source sau khi hash; revision cần
preparation/review riêng và regenerate toàn bộ candidate provenance.

`hcl2.loads` PASS và `terraform fmt -check -diff -no-color demo/terraform_v1` exit 0.
Đây không phải provider-backed Terraform validation hay Checkov scan.

## Intended supported rules — NOT scanner observations

| Check ID | Resource | Design rationale |
|---|---|---|
| `CKV_AWS_260` | `aws_security_group_rule.http_ingress` | Public IPv4 ingress on TCP port 80; inspect unrestricted-ingress control semantics. |
| `CKV_AWS_382` | `aws_security_group_rule.open_egress` | Unrestricted outbound IPv4 traffic; preserve inbound/outbound distinction. |
| `CKV_AWS_355` | `aws_iam_policy.demo_pass_role` | Single Allow iam:PassRole statement with Resource=*; inspect unconstrained IAM resource scope. |
| `CKV2_AWS_11` | `aws_vpc.demo` | VPC with no associated aws_flow_log in the complete local root-module inventory. |

CKV_AWS_260 cần literal direction/ports/protocol/CIDR và SG/VPC reference;
CKV_AWS_382 cần evidence egress và không được suy ra inbound exposure.
CKV_AWS_355 cần IAM parse hợp lệ, một Allow statement, literal Action/Resource,
scanner evaluated-key scope khớp statement. CKV2_AWS_11 cần complete inventory,
verified VPC identity và verified absence of matching flow-log relation.
Applicability vẫn theo frozen CSV, không tự đặt feature values. Thiếu source/location,
ambiguous statement/graph/reference hoặc domain mismatch phải được xử lý theo accepted
adapter; không giả định rule trong allowlist là scorable. Có thể có failed rules ngoài
10-rule scope; không dự đoán ID/count cụ thể. Scan toàn bộ rules, giữ mọi failed finding,
unsupported/unscorable có explicit reason, score/rank null và vẫn gây REVIEW.

## Predeclared contexts and feature contract

| Context | environment | asset_criticality | data_sensitivity | Provenance profile |
|---|---|---|---|---|
| A — Development | dev | low | low | CTX01 |
| B — Production | prod | high | high | CTX08 |

Các values đã đối chiếu frozen domains. CTX profile chỉ provenance, không predictor.
Cùng fixture bytes/model cho cả hai contexts; một tuple cho một scan. `context_id`
và `run_id` thực tế chưa được tính. Expected relationship: same artifact_id,
different context_id và run_id theo accepted contract. Không yêu cầu score/rank/gate đổi.

Predictor order không thay đổi: environment, asset_criticality, data_sensitivity,
internet_exposure, reachability, privilege_impact, resource_role, public_access,
wildcard_action, wildcard_resource, encryption_missing, logging_missing, severity_numeric.
Không ID/label/target vào X. D-022 severity lookup duy nhất. `unknown`, `not_applicable`,
`no` khác nhau; privilege `0`, `1`, `2`, `3`, `unknown`, `not_applicable` riêng biệt.
Không dựng feature vector cho fixture trong D-040A.

## Observed runtime and provider readiness

Ubuntu 24.04.5 LTS / WSL2, linux_amd64; Python 3.12.3; NumPy 2.5.3;
pandas 3.0.5; scikit-learn 1.9.1; joblib 1.6.0; Terraform 1.16.2;
Checkov 3.3.17 trong `.venv`. Runtime model metadata khớp. Repo và `/tmp` writable;
available disk snapshot 1017587515392 bytes, không đảm bảo disk tương lai.

Pin Terraform `= 1.16.2`, AWS provider `hashicorp/aws = 5.100.0` cho linux_amd64.
Version được chọn từ local cache availability và compatibility với standalone SG
resource syntax, không từ predictions. Binary hiện có tại
`/home/phanquan277/.terraform.d/plugin-cache/registry.terraform.io/hashicorp/aws/5.100.0/linux_amd64/terraform-provider-aws_v5.100.0_x5`,
706945176 bytes, SHA-256
`8cb98768bcea942df561a918d65a8751f787ab348f7498bdfe6667dffcebd528`, readable/executable.
Version provenance hiện dựa trên cache layout; registry authenticity/signature chưa
verified. Không có active ~/.terraformrc hoặc TF environment overrides được quan sát.
Không provider-backed init/validate được chạy. Không lockfile được tạo/copied.

**PROVIDER READINESS: PARTIAL. Official execution vẫn bị chặn tại provider-readiness
condition cho đến khi có resolution được review/authorize riêng.** Local binary có
sẵn không chứng minh provider initialization offline hoặc package authenticity.

Accepted `safe_tf_files()` kiểm tra symlink trên toàn snapshot sau init/validate.
Theo [Terraform CLI configuration documentation](https://developer.hashicorp.com/terraform/cli/config/config-file),
unpacked mirror installation tạo symlinks; packed distribution ZIP được extract.
Plugin cache vẫn cần registry metadata và có thể dùng symlinks. Suy luận từ docs và
accepted code: chỉ bật `TF_PLUGIN_CACHE_DIR` hoặc dùng unpacked cache làm mirror có
thể gây `PROVENANCE_ERROR`; không bypass guard hoặc thay accepted code.

Resolution ưu tiên, **chưa thực hiện**: xác minh original provider distribution ZIP
`terraform-provider-aws_5.100.0_linux_amd64.zip`, đặt trong packed filesystem mirror
với canonical registry layout; temporary approved `.tfrc` ngoài repository chỉ chứa
mirror cho hashicorp/aws, không direct fallback; unset TF_PLUGIN_CACHE_DIR. Không
đóng ZIP tự tạo từ binary cache rồi gọi đó là origin-signed package. Cần freeze/hash
archive, mirror/profile configuration, verify regular installed files/no symlinks,
provider-backed init/validate và source-manifest stability trong approved temporary
readiness fixture trước official execution. Nếu không có archive trustworthy local,
phải xin authorization riêng cho exact pinned dependency download; không silently
network/install/fallback, không đổi version. D-040A không provision package/config.

Future readiness command, chỉ sau approval cho provider setup:
`TF_CLI_CONFIG_FILE=<approved-temporary-config> terraform init -backend=false -input=false -no-color`
trong approved disposable readiness root, sau đó `terraform validate -no-color`.
Đây không phải lệnh đã chạy trên candidate. Timeout accepted CLI: init 180s,
validate 120s, Checkov 300s. Timeout/network/provider failure -> ERROR/20, stop.

Lockfile policy: chưa có candidate lockfile; không copy lockfile dự án khác.
Init sau này có thể tạo `.terraform.lock.hcl` trong isolated working copy; accepted
CLI không export/retain lockfile SHA và cleanup snapshot. Không tuyên bố lock được
lưu trong JSON. Provider package/profile hashes và version phải được freeze trong
readiness review; nếu cần retained lock bytes/hash hoặc bổ sung lock vào fixture,
phải có preparation amendment trước execution và provenance cập nhật, không tự sửa
candidate này sau review. Không chạy plan/apply hoặc sử dụng AWS credentials.

## Separate providerless smoke evidence

Disposable `/tmp` fixture, không phải official candidate, chỉ Terraform requirement
và locals: init `-backend=false -input=false -no-color` exit 0, validate `-no-color`
exit 0; Checkov `--framework terraform -o json --soft-fail --download-external-modules false`
exit 0. Summary-only JSON: passed=0, failed=0, skipped=0, parsing_errors=0,
resource_count=0, checkov_version=3.3.17; accepted strict parser trả [] và version
3.3.17. Temp fixture đã cleanup. Không model load/inference. Smoke này chỉ xác nhận
providerless tool/parser path, không xác nhận AWS-backed fixture viability/scorability.

## Planned commands and destinations — NOT EXECUTED

Run từ repository root với reviewed provider environment, không credentials.
Tạo parent `results/prototype/gate_v1/demo_v1/` chỉ trong authorized execution khi
review xong; parent phải là directory không symlink. D-040A không tạo directory đó.
Tất cả bốn final files phải absent ngay trước context A và các destination B absent
trước context B. Không --force, overwrite, retry hoặc normalize exit 10 thành 0.

### CONTEXT-A — chỉ thực thi sau authorization riêng

```bash
.venv/bin/python -B -m scripts.run_prototype_gate_v1 --terraform demo/terraform_v1 --environment dev --asset-criticality low --data-sensitivity low --output results/prototype/gate_v1/demo_v1/context_dev.json
```

### CONTEXT-B — chỉ thực thi sau authorization riêng

```bash
.venv/bin/python -B -m scripts.run_prototype_gate_v1 --terraform demo/terraform_v1 --environment prod --asset-criticality high --data-sensitivity high --output results/prototype/gate_v1/demo_v1/context_prod.json
```

Checksum validation phải chạy từ directory chứa JSON vì accepted sidecar ghi
basename, không repo-relative path:

```bash
(cd results/prototype/gate_v1/demo_v1 && sha256sum -c context_dev.json.sha256)
(cd results/prototype/gate_v1/demo_v1 && sha256sum -c context_prod.json.sha256)
```

Chỉ thực hiện từng lệnh validation khi pair tương ứng tồn tại; không chạy lúc
preparation. Giữ stdout/stderr, exact command, actual exit code/start-end timestamps
ngoài official JSON/checksum schema hoặc trong later authorized execution record.

## Predeclared engineering criteria

- All accepted D-039, D-038, D-037D, D-022 and 61 upstream hashes pass immediately before and after execution.
- Subsequently reviewed fixture bytes match this candidate manifest; both contexts use the same fixture and model.
- Provider-backed readiness is resolved and reviewed before official execution; no unapproved install/network fallback.
- Terraform init/validate and whole-root Checkov complete; strict parser preserves all failed occurrences.
- failed_findings_total = supported_findings + unsupported_findings + unscorable_findings; array counts reconcile.
- Unsupported and unscorable rows remain visible, have null scores/ranks and explicit reasons; no fabricated severity/features.
- Supported rows have exact 12 context features plus D-022 numeric severity, all valid frozen domains; no IDs/labels/targets in X.
- At least two distinct supported findings are actually scored in each context; this is demo adequacy, not a scientific criterion.
- Raw finite scores are neither clipped, rounded before ranking, nor normalized; genuine ties use 1+G+(M-1)/2.
- Gate semantics and process exit codes reconcile: complete zero-failure PASS/0; complete findings REVIEW/10; unreliable ERROR/20.
- Valid phase8-security-gate-v1 JSON and exact basename checksum pair exist; accepted schema validator and read-only independent QA pass.
- Artifact IDs agree and match candidate; context/run identities follow accepted contract; no required score/rank/status change across contexts.
- Original source and all frozen artifacts stay unchanged; no overwrite/retry/retraining/scientific metric.

REVIEW/10 có thể là operational success. PASS/0 là complete scan không failed checks,
không proof of security; PASS/0 không đạt mục tiêu ranking của candidate này.
Không xác định success chỉ bằng file tồn tại. Gọi accepted read-only JSON validator,
verify checksum basename/hashes, finite values, count reconciliation và độc lập tính
expected ranks từ saved scores trong later authorized QA; không scientific metrics.

## Stop and context-B continuation policy

- Any frozen source, model trust, severity mapping, policy, acceptance or fixture hash mismatch.
- Any output JSON or checksum sidecar already exists, including a dangling symlink.
- Unresolved provider readiness, unapproved dependency/network use, timeout or init/validate failure.
- Malformed, incomplete or contradictory scanner JSON; untrusted source path, identity collision or lost failed finding.
- Model trust/load failure; unexpected feature literal; invalid/nonfinite scoring; unsupported/unscorable visibility loss.
- Missing/corrupt/partial JSON-checksum pair; contradictory schema/count/gate/exit status.
- Any necessary stage incomplete; ERROR/20, unexpected exit, or demo adequacy below two supported scored findings.
- Context A failure or inadequacy prevents Context B. Preserve actual output/exit; no deletion, retry or silent fixture/context/code amendment.

**Continue B iff A exit=10, gate=REVIEW, complete required stages/trust, pair/schema/
counts/provenance/domain/rank QA PASS và >=2 distinct supported scored findings.**
A PASS/0 có thể hợp lệ nhưng không đạt adequacy, nên stop before B. Nếu B thiếu
adequacy, giữ actual result và ghi limitation. Không chọn alternative contexts hoặc
chỉnh fixture dựa trên scores. Partial package do I/O phải preserve và STOP; không
xóa, retry hoặc fix accepted prototype. Revision/bug cần checkpoint riêng.

## Later separately authorized procedure

1. D-040B independent preflight review và researcher review candidate/contexts/policy.
2. Resolve và review provider-backed readiness không prediction; freeze approved
   dependency/profile provenance và mọi candidate amendment nếu thật sự cần.
3. Verify D-039 acceptance + nine sources, D-038 six anchors, D-037D five, D-022,
   all 61 upstream refs và accepted checksum records; capture git state.
4. Verify reviewed candidate hashes/manifest/artifact identity, exact context tuple,
   runtime/provider profile, original-source cleanliness và output absence.
5. Chỉ sau execution authorization riêng: create safe destination parent, execute A
   exactly once, record actual exit/stdout/stderr/time, preserve pair kể cả ERROR.
6. QA A JSON/checksum/schema/counts/feature/score/rank/gate/provenance; apply frozen
   continuation policy, stop on any issue, no automatic retry.
7. Nếu permitted, execute B exactly once với source/model identical; QA B tương tự.
8. Compare actual artifact/context/run identity, scores/ranks/ties/status transparently;
   giữ unchanged outcomes; verify originals/frozen hashes sau run.
9. Report factual operational evidence và limitations; researcher acceptance sau review,
   không tự ghi D-040 accepted hoặc update research inference.

## Thesis / defense evidence plan

- Fixture overview with five static resources and independently synthetic provenance.
- Accepted workflow: source snapshot -> init/validate -> whole-root Checkov -> occurrence normalization -> feature adapter -> trusted model -> raw scores -> tie-aware ranks -> gate -> JSON/checksum.
- Predeclared Context A and B, source hashes/artifact identity and model/policy/severity provenance.
- Actual tool versions; later reviewed provider package/profile hashes and readiness evidence.
- Later actual failed supported/unsupported/unscorable findings, contextual features, raw scores and expected ranks/tie sizes.
- Later actual exit codes, execution-status evidence, JSON schema/count QA and checksum validation.
- Transparent unchanged ranks/ties/context results if observed; provider/extractor/rule scope limitations.
- Operational illustration only; no scientific performance chart, causal claim or generalization evidence from deployment predictions.

Không mock official preview JSON/screenshot/numeric result. Có thể trình bày pipeline
sequence và source snippet bây giờ; actual scores/screenshots chỉ sau authorized run.
Supported rule scope không chứng minh unseen-rule/general deployment generalization.
Static scans không proof of security; deployment score không exploit probability,
CVSS hoặc absolute risk. D-030 OOF, D-033 inference và D-036 interpretation giữ nguyên.

## Candidate deliverables and verification

- `demo/terraform_v1/versions.tf`, `demo/terraform_v1/main.tf` — new synthetic source.
- `docs/phase8_d040_demo_plan_v1.md` — preparation/execution plan.
- `results/prototype/gate_v1/d040_demo_preflight_candidate_v1.json` — candidate only.
- `results/prototype/gate_v1/d040_demo_preflight_candidate_v1.sha256` — covers plan,
  both source files và candidate manifest; run `sha256sum -c` từ repository root.

Manifest record source file sizes/hashes, candidate identity, domains/contexts,
accepted trust anchors, dependencies/readiness, smoke evidence, planned commands,
unused outputs, criteria/stops/evidence requirements và no-preview declarations.
No metadata self-hash: plan/source hashes nằm trong manifest; external checksum covers
manifest. D-039/D-038/D-037D/61 upstream are verified before/after, `git diff --check`
required PASS; chỉ đúng năm deliverables mới được phép thêm, old files unchanged.

Prepared at UTC: 2026-10-08T16:16:40.788799+00:00. This timestamp records preparation, not execution/acceptance.
