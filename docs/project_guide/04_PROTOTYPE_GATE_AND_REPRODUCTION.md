# 04 — Prototype, gate và cách kiểm tra/tái lập

[Trước](03_METHODS_ML_AND_EVALUATION.md) · [Tiếp](05_SOURCE_CODE_MAP.md) · [Evidence index](EVIDENCE_INDEX.md)

## Đọc acceptance trước khi chạy

`IMPLEMENTED`: D-038 package, D-039 implementation, D-040D–F demo đã accepted. Tài liệu này **không cấp lại quyền rerun frozen demo**. Các command gây scan/predict/write bên dưới chỉ là hướng dẫn cho một lần chạy riêng được cho phép sau này, với output mới; task documentation không thực thi chúng.

Nguồn: [active policy](../../results/main_benchmark/phase8_prototype_policy_v1.json), [D-038 metadata](../../results/prototype/model_v1/deployment_model_v1_metadata.json), [D-039 acceptance](../../results/prototype/gate_v1/security_gate_v1_acceptance.json), [D-040 acceptance](../../results/prototype/gate_v1/d040_demo_evidence_v1_acceptance.json).

### Package contract

[trust.py](../../scripts/prototype_v1/trust.py) `load_accepted_model` kiểm các fixed SHA anchors, checksum records, acceptance, policy/model identity, predictors/categories/RF parameters, runtime versions và frozen training sources **trước deserialize**. Đọc byte snapshots qua no-follow descriptors; load đúng bytes đã kiểm, không mở lại đường dẫn sau verify. Sau deserialize còn kiểm pipeline/encoder/estimator structure. Không thay anchors để ép package lạ pass.

Model `rf_severity_context_deployment_v1`: fit toàn bộ300,13predictors, purpose `operational_prototype`, `deployment_model_scientifically_evaluated=false`. Model SHA:

```text
5ed8eb2bb44af178a748c1d6902917f5459a4361ba8171a5181960a06c6eb4c1
```

D-030 vẫn là nguồn scientific OOF performance. Chạy demo với model này không tạo holdout evaluation mới.

## Môi trường và CLI thật

Root WSL đang dùng: `/home/phanquan277/projects/context-aware-iac-security-gate`. Có thể dùng trực tiếp `.venv/bin/python` mà không activate. Nếu dùng shell tương tác, file `.venv/bin/activate` là cơ chế activate; không cài hoặc upgrade dependency chỉ để đọc tài liệu.

Runtime trong metadata: Python3.12.3, numpy2.5.3, pandas3.0.5, scikit-learn1.9.1, joblib1.6.0. [versions.lock](../../versions.lock): Terraform1.16.2, Checkov3.3.17. D-040 fixture dùng AWS provider5.100.0; các historical candidates có version set khác, không lấy một version demo thay cho toàn corpus. XGBoost được pin trong environment **không có nghĩa đã chạy experiment XGBoost**.

CLI được kiểm bằng `--help` trong task tài liệu, exit0:

```bash
cd /home/phanquan277/projects/context-aware-iac-security-gate
.venv/bin/python -B -m scripts.run_prototype_gate_v1 --help
```

Required flags: `--terraform`, `--environment {dev,prod}`, `--asset-criticality {low,high}`, `--data-sensitivity {low,high}`, `--output`. **Không có `--context-json`, `--force` hoặc model-path flag.** Business context JSON tồn tại trong output; input hiện là ba flags, không phải file context JSON. Nguồn: [runner](../../scripts/run_prototype_gate_v1.py), `parser`.

### Command chỉ đọc đã kiểm chứng

Sau khi ở repository root, đoạn này đọc JSON/package, kiểm SHA và schema, không load model, không scan/predict/write:

```bash
.venv/bin/python -B - <<'PY'
import json
from pathlib import Path
from scripts.run_prototype_gate_v1 import verify_output_package
from scripts.prototype_v1.ranking_gate_schema import validate_output
from scripts.prototype_v1.trust import _verify_bundle, ANCHORS, REPO
_verify_bundle(REPO, ANCHORS)
policy = json.loads(Path('results/main_benchmark/phase8_prototype_policy_v1.json').read_text())
for name in ('dev', 'prod'):
    path = Path(f'results/prototype/gate_v1/demo_v1/context_{name}.json')
    verify_output_package(path)
    validate_output(json.loads(path.read_text()), policy)
    print(name, 'checksum/schema PASS')
PY
```

Đã chạy logic này: exit0, dev/prod PASS và D-038 anchors/metadata PASS. `_verify_bundle` là helper nội bộ, dùng cho audit snapshot hiện tại; **không thay cho toàn bộ runtime/model-structure validation** của `load_accepted_model`. Khi mismatch, dừng và đối chiếu acceptance/hash; không deserialize package chưa được trust.

### Command reproduction có side effects — không chạy trong task tài liệu

Lần chạy tương lai phải có approval riêng nếu dùng frozen checkpoint. Đặt tên output mới; `/tmp` parent phải tồn tại và cả JSON lẫn sidecar phải chưa tồn tại:

```bash
.venv/bin/python -B -m scripts.run_prototype_gate_v1 \
  --terraform demo/terraform_v1 \
  --environment dev \
  --asset-criticality low \
  --data-sensitivity low \
  --output /tmp/project-guide-context-dev-new.json

.venv/bin/python -B -m scripts.run_prototype_gate_v1 \
  --terraform demo/terraform_v1 \
  --environment prod \
  --asset-criticality high \
  --data-sensitivity high \
  --output /tmp/project-guide-context-prod-new.json
```

Các flags đã đối chiếu code/help và [actual invocation A](../../results/prototype/gate_v1/d040_demo_evidence_v1/context-a-invocation.json), [B](../../results/prototype/gate_v1/d040_demo_evidence_v1/context-b-invocation.json). **Lệnh trên là CLI hợp lệ, chưa hứa tái lập environment cô lập của D-040.** Runner tạo temporary source copy, Terraform init có thể tải provider/modules, validate, Checkov scan, model inference, ghi JSON và `.json.sha256`. Không cloud deployment. Không ghi đè saved accepted outputs. Timestamp/run provenance có thể khác, không kỳ vọng output byte hash giống chỉ vì cùng input.

D-040 thực tế bọc command bằng `/usr/bin/unshare -Urn --`, dùng provider mirror/config cục bộ và environment cô lập. `TF_CLI_CONFIG_FILE` trỏ file ngoài repo `/home/phanquan277/.local/share/context-aware-iac-security-gate/d040_provider_mirror_v1/terraform-cli.tfrc`; AWS config/credentials trỏ `/dev/null`, metadata disabled. Mirror AWS5.100.0 linux_amd64 package SHA `1589a2266af699cbd5d80737a0fe02e54ec9cf2ca54e7e00ac51c7359056f274`. Fresh clone chưa chắc có mirror này. Xem [provider readiness](../../results/prototype/gate_v1/d040_provider_readiness_v1.json); không suy từ lockfile rằng offline init luôn thành công.

Lệnh bên trong runner, đã đọc ở [terraform_checkov.py](../../scripts/prototype_v1/terraform_checkov.py):

```text
terraform init -backend=false -input=false -no-color    (timeout 180s)
terraform validate -no-color                          (timeout 120s)
<repo>/.venv/bin/checkov -d <temporary-working-root> --framework terraform
    -o json --soft-fail --download-external-modules false  (timeout 300s)
```

Không chạy các lệnh này trực tiếp trên frozen fixtures chỉ để “kiểm tra nhanh”: init ghi local state/lock/cache. Historical GenIaC scan dùng `--file main.tf --output json --quiet`; đừng trộn command đó với prototype directory scan.

## JSON và exit codes

Schema nằm trong [policy](../../results/main_benchmark/phase8_prototype_policy_v1.json) `json_schema`; checker thực tế là [validate_output](../../scripts/prototype_v1/ranking_gate_schema.py). Top-level fields:

```text
schema_version, run_id, artifact_id, context_id, created_at_utc,
input, business_context, tool_versions, model_provenance,
execution_status, gate_status, exit_code, counts,
ranked_supported_findings, unsupported_findings, warnings, errors
```

Supported row chứa source identity/span, severity/version, context_features, finite `priority_score`, `priority_rank_expected`, `priority_tie_group_size`. Expected rank = `1 + số score lớn hơn + (số tied-1)/2`; finding_id chỉ ổn định presentation trong tie. Unsupported/unscorable có null score/rank và explicit reason. Ground-truth fields human_rank/relevance/y không thuộc inference payload.

| Trường hợp | State / exit | Cách xử lý |
|---|---|---|
| Complete run, không failed finding | PASS / 0 | Không đồng nghĩa secure deployment |
| Complete run, còn failed finding, kể cả unsupported/unscorable | REVIEW / 10 | Xem ranked và unscored findings; không nhầm exit10 là crash |
| Input/tool/parser/provenance/model/execution failure | ERROR / 20 | Xem errors + execution_status; không suy raw counts là completed result |
| CLI `--help` | help / 0 | Không scan/predict |

**Không có RF risk threshold cho gate.** Threshold không được suy từ min/max score. High score là ưu tiên tương đối trong ranking, không xác suất sự cố.

`write_exclusive` không overwrite; symlink/unsafe parent/output tồn tại bị từ chối. JSON và sidecar ghi tuần tự, không atomic pair; I/O failure có thể để partial file. Dùng `verify_output_package` phát hiện; không tự xóa/ghi đè/retry package dở. `TERRAFORM_INIT_ERROR` có thể do mirror/network; Checkov parse/tool failure không được coi là clean scan. Unsupported constructs trong adapter có thể là unscorable, khác unknown categorical hợp lệ.

## D-040 A/B: kết quả thật

Input [main.tf](../../demo/terraform_v1/main.tf) và [versions.tf](../../demo/terraform_v1/versions.tf); **không có `.terraform.lock.hcl` trong official fixture hiện tại**. Lockfile generated trong working copy/readiness environment không phải source artifact của fixture. Provider provenance nằm ở readiness/invocation artifacts đã dẫn. Artifact ID cả hai:

```text
3179f875ccff2ef4ae11de12626e02b4966cf16b472a6fc6f45ff688f0358481
```

| | A: dev/low/low CTX01 | B: prod/high/high CTX08 |
|---|---|---|
| Failed / supported / unsupported / unscorable | 7 / 4 / 3 / 0 | 7 / 4 / 3 / 0 |
| Gate/process exit | REVIEW / 10 | REVIEW / 10 |
| Unsupported rules | CKV2_AWS_5, CKV_AWS_289, CKV2_AWS_12 | Giữ nguyên |

| Rule / resource | A score | B score | A/B expected rank |
|---|---:|---:|---:|
| CKV_AWS_260 / aws_security_group_rule.http_ingress | 0.7988136766948564 | 0.6885630902469767 | 1 / 1 |
| CKV_AWS_355 / aws_iam_policy.demo_pass_role | 0.7390452945714746 | 0.6731092279596415 | 2 / 2 |
| CKV_AWS_382 / aws_security_group_rule.open_egress | 0.5423370476073534 | 0.523611943525243 | 3 / 3 |
| CKV2_AWS_11 / aws_vpc.demo | 0.009356597052396097 | 0.10570904798988472 | 4 / 4 |

Nguồn trực tiếp [context_dev.json](../../results/prototype/gate_v1/demo_v1/context_dev.json), [context_prod.json](../../results/prototype/gate_v1/demo_v1/context_prod.json), `ranked_supported_findings`; keys match bằng finding_id, không chỉ row order. VPC finding ID `2be1a92a47c98d71dc22d7dc7c3aee95c98326077112fb0443018b283ea5530d`; IAM ID `25b31d9f7bf9ae7010bd84141223d00475bb0645bd1026851a69d5af33dce840`. IAM trace có privilege3/wildcard_resource=yes; đây là demo finding riêng, không phải finding P4V1-S001.

Ba scores giảm và logging score tăng khi chuyển prod/high/high; không có monotonicity guarantee trong RF. Ranks không đổi; không claim context luôn thay đổi ranking hoặc prod luôn tăng điểm. REVIEW giữ nguyên vì có failed findings, không phải scores vượt threshold.

| Artifact | SHA-256 |
|---|---|
| context_dev.json | `a4a3e98f21bde2592f5baeae31527f06903d7275825311a9697a9caf0e290b65` |
| context_prod.json | `8b1a3a23cf0e964b360e3863e889270a0b6f97002b74bbfedec0e1b2574430df` |
| D-040 evidence manifest | `8e4e0b5bc2bf4f971c0d353c1fa4fff3fad99e07ccac3bc748f10d4933f353f3` |
| D-040 acceptance JSON | `af641dd6dc86afff6d097e97ff4be9b3b6566200e18bb0f49527dcfd6c8b55aa0a36` |

Provenance sources: [manifest](../../results/prototype/gate_v1/d040_demo_evidence_v1_manifest.json), [execution A](../../results/prototype/gate_v1/d040_demo_evidence_v1/context-a-execution.json), [execution B](../../results/prototype/gate_v1/d040_demo_evidence_v1/context-b-execution.json), [inventory](../../results/prototype/gate_v1/d040_demo_evidence_v1/evidence_inventory.json). Có15 selected archived logs. **Raw Checkov stdout JSON của lần demo không được archive đầy đủ**; normalized output + execution logs/checksums không lấp hoàn toàn gap đó.

## Actual và mock

| Bằng chứng | Terraform / Checkov / ML | Phạm vi kết luận |
|---|---|---|
| D-040 accepted A/B | Actual init/validate, actual Checkov, actual accepted model inference; fixture synthetic | Integration demo một fixture/hai contexts, không deployment hoặc independent evaluation |
| `test_mocked_cli_end_to_end_writes_review_json` | Mocked execution paths | Control flow/JSON mechanics |
| `test_real_checkov_json_on_synthetic_s3_without_model` | Real Checkov, không model | Scanner normalization boundary |
| `test_actual_tools_complete_pass_json_pair_with_mock_model` | Actual tools, mock model | Tool/output integration, không actual prediction evidence |
| `test_providerless_terraform_and_zero_resource_checkov` | Providerless Terraform/Checkov | Không chứng minh provider-backed compatibility |

Nguồn test names: [test_prototype_gate_v1.py](../../scripts/test_prototype_gate_v1.py). D-039 acceptance ghi **176 prototype tests +36 frozen-semantic tests PASS** tại checkpoint đó; đó không phải full-suite count hiện tại và không phải tests được chạy lại trong task này. Task tài liệu chỉ kiểm code/help/checksum/schema, không kích hoạt tests có subprocess/scan.
