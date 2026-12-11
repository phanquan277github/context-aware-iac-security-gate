# Defect và test-design findings

Không tự sửa frozen production runtime. Missing scanner detection có thể là test-design/scope limitation; không tự gán là model bug.

## IAM-REFERENCE — REVIEW REQUIRED

- Expected gate: REVIEW; actual: REVIEW; exit: 10.
- Assertions không đạt: Expected finding missing/nonunique: CKV_AWS_355/aws_iam_policy.p.
- Evidence: `/home/phanquan277/projects/context-aware-iac-security-gate/results/prototype/phase8_extended_v1/run_20261114_01/cases/IAM-REFERENCE` (result.json, raw Checkov, tool logs, qa.json).
- Exact reproduction argv: `["/usr/bin/unshare", "-Urn", "--", "/home/phanquan277/projects/context-aware-iac-security-gate/.venv/bin/python", "-B", "/home/phanquan277/projects/context-aware-iac-security-gate/tests/phase8_extended/observe_cli.py", "--evidence-dir", "/home/phanquan277/projects/context-aware-iac-security-gate/results/prototype/phase8_extended_v1/run_20261114_01/cases/IAM-REFERENCE", "--", "--terraform", "/home/phanquan277/projects/context-aware-iac-security-gate/tests/phase8_extended/fixtures/iam/reference", "--environment", "dev", "--asset-criticality", "low", "--data-sensitivity", "low", "--output", "/home/phanquan277/projects/context-aware-iac-security-gate/results/prototype/phase8_extended_v1/run_20261114_01/cases/IAM-REFERENCE/result.json"]`; dùng fresh output/evidence dir để không overwrite.
- Triage: đối chiếu raw scanner outcome với fixture, rồi adapter/core contract; không đổi expected sau kết quả. Severity chưa adjudicate; cần đọc actual error trước khi gọi là production defect.
- Proposed correction: nếu fixture sai, tạo revision manifest mới và giữ failed evidence; nếu runtime sai, lập authorized corrective checkpoint, không patch tại đây.

## IAM-RESTRICTED — REVIEW REQUIRED

- Expected gate: REVIEW; actual: PASS; exit: 0.
- Assertions không đạt: Unexpected process return code; Unexpected gate state.
- Evidence: `/home/phanquan277/projects/context-aware-iac-security-gate/results/prototype/phase8_extended_v1/run_20261114_01/cases/IAM-RESTRICTED` (result.json, raw Checkov, tool logs, qa.json).
- Exact reproduction argv: `["/usr/bin/unshare", "-Urn", "--", "/home/phanquan277/projects/context-aware-iac-security-gate/.venv/bin/python", "-B", "/home/phanquan277/projects/context-aware-iac-security-gate/tests/phase8_extended/observe_cli.py", "--evidence-dir", "/home/phanquan277/projects/context-aware-iac-security-gate/results/prototype/phase8_extended_v1/run_20261114_01/cases/IAM-RESTRICTED", "--", "--terraform", "/home/phanquan277/projects/context-aware-iac-security-gate/tests/phase8_extended/fixtures/iam/restricted", "--environment", "dev", "--asset-criticality", "low", "--data-sensitivity", "low", "--output", "/home/phanquan277/projects/context-aware-iac-security-gate/results/prototype/phase8_extended_v1/run_20261114_01/cases/IAM-RESTRICTED/result.json"]`; dùng fresh output/evidence dir để không overwrite.
- Triage: đối chiếu raw scanner outcome với fixture, rồi adapter/core contract; không đổi expected sau kết quả. Severity chưa adjudicate; cần đọc actual error trước khi gọi là production defect.
- Proposed correction: nếu fixture sai, tạo revision manifest mới và giữ failed evidence; nếu runtime sai, lập authorized corrective checkpoint, không patch tại đây.

