# 01 — Kiến trúc và luồng dữ liệu

[Bắt đầu](00_START_HERE.md) · [Tiếp: dữ liệu](02_DATASET_FEATURES_GROUND_TRUTH.md) · [Evidence index](EVIDENCE_INDEX.md)

## Hai workflow, hai loại bằng chứng

`IMPLEMENTED` — sơ đồ dưới đây mô tả artifact/code hiện có, không phải sơ đồ thư mục dự kiến trong thesis.

```mermaid
flowchart TD
  S[GenIaC source và manifest] --> T[Terraform candidate Tier A]
  T --> C[Checkov 3.3.17 raw findings]
  C --> N[Normalize và lọc 10 research rules]
  N --> F[369 findings: context + Evidence v1]
  F --> B[40 artifacts và controlled scenario context]
  B --> H[Blind packet: researcher adjudication]
  H --> Y[Frozen human rank, relevance, target]
  B --> K[Benchmark 300 rows / 10 families]
  Y --> K
  K --> M[Severity / Context rule / family OOF RF]
  M --> E[Scenario metrics, paired statistics, diagnostics]
  K --> D[D-038 full-data operational fit]
  D --> P[Trusted deployment package]
  I[Terraform root + 3 context flags] --> V[Isolated copy: init / validate / Checkov]
  V --> O[Operational identity + supported rule adapter]
  O --> PRED[Trusted package prediction]
  P --> PRED
  O --> U[Unsupported / unscorable retained]
  PRED --> G[Rank + gate JSON / checksum]
  U --> G
```

D-030 OOF scores cung cấp metric khoa học; D-038 fit toàn bộ 300 chỉ cung cấp package inference. Gate không gọi scientific evaluator. Artifact source ID, run ID và context ID của gate không phải tự động cùng namespace với research finding ID.

## Research stages và invariants

| Stage | Input → output thực | Xử lý / invariant / failure | Code và kiểm tra |
|---|---|---|---|
| Acquisition/tiering | Source → [corpus manifest](../../dataset/main/manifests/geniac_corpus_manifest.csv) | Giữ source SHA; không dùng untracked status để loại dữ liệu; Terraform validation không phải security label | [build_geniac_corpus_manifest.py](../../scripts/build_geniac_corpus_manifest.py), [provenance](../dataset_source_provenance.md) |
| Scan | Tier A HCL → [run metadata](../../results/security_scans/checkov/geniac_tier_a/run_metadata.json), raw JSON, scan_summary/findings_raw CSV | Checkov failed là scanner observation; parsing failure phải tách; không tự gán severity thiếu | [scan_geniac_tier_a_checkov.py](../../scripts/scan_geniac_tier_a_checkov.py) |
| Normalize/scope | Raw table → [normalized](../../dataset/main/findings/geniac_tier_a_checkov.csv) → [research scope](../../dataset/main/research_scope/research_scope_findings.csv) | Stable identity; lọc approved rules, không lọc chỉ vì khó extract | [normalize_geniac_checkov_findings.py](../../scripts/normalize_geniac_checkov_findings.py), `stable_hash`; [build_research_scope_findings.py](../../scripts/build_research_scope_findings.py) |
| Features | Scope CSV + HCL + schema/taxonomies → [features_v1](../../results/main_context_features/features_v1.csv) | Applicability guard sau extraction; source failure khác uncertainty; evidence theo finding | [extractor](../../scripts/extract_finding_context_features.py), `extract_features`, `enforce_applicability`; [builder](../../scripts/context_evidence.py), `build_evidence`; [tests](../../scripts/test_context_evidence.py) |
| Select/context | 369 features → [scope manifest](../../dataset/main/manifests/phase4_tier3_scope_v1.csv), [context](../../dataset/main/context/phase4_scenario_context_v1.csv) | Artifact >=3 findings; giữ tất cả finding của artifact được chọn; context kiểm soát trước labels | [build_phase4_tier3_scope.py](../../scripts/build_phase4_tier3_scope.py), `build_rows`; [build_phase4_scenario_context.py](../../scripts/build_phase4_scenario_context.py), `allocate_profiles`; tests tương ứng |
| Annotation/target | Blind packet → annotation → derived targets → benchmark | Rank duy nhất 1..N; freeze trước ML; target/relevance không làm predictors | [annotation validator](../../scripts/validate_phase4_annotation.py), `validate_rows`; [freeze](../../results/main_annotation/phase4_annotation_freeze_v1.json); [target manifest](../../results/main_annotation/phase4_derived_targets_v1.json) |
| Methods | Benchmark + folds + frozen policy → scores/OOF/metrics | Fit chỉ train families; một OOF score/finding/config; giữ ties | [RF](../../scripts/evaluate_random_forest_v1.py), `fit_predict_fold`, `validate_oof_population`; [metric tests](../../scripts/test_evaluate_severity_baseline_v1.py) |
| Inference science | Paired scenario metrics → family-aware statistics | Không giả 40 scenarios độc lập; không tuning sau kết quả | [compare](../../scripts/compare_phase4_methods_v1.py), `exact_family_permutation`, `holm_adjust`; [tests](../../scripts/test_compare_phase4_methods_v1.py) |

`NOT_VERIFIED`: chưa xác định được một entrypoint tái tạo trọn bộ benchmark/derived-target freeze từ đầu mà không ghi đè artifact. JSON manifests cho phép kiểm join/transform; không vì vậy bịa `build_benchmark.py` hoặc CLI. Các scripts normalize/scope có I/O ở top level: **không import hoặc gọi `--help` tùy tiện**.

## Operational stages

| Stage | Input/output, invariant | Code/test |
|---|---|---|
| CLI/trust | 5 required flags; context theo allowed domains; verify anchors/metadata trước deserialize; existing output bị từ chối | [runner](../../scripts/run_prototype_gate_v1.py), `parser`, `_output_path`; [trust](../../scripts/prototype_v1/trust.py), `load_accepted_model`; [prototype tests](../../scripts/test_prototype_gate_v1.py) |
| Source isolation | Snapshot Terraform root, reject unsafe paths; init/validate/scan trên bản sao tạm; kiểm source không đổi | [terraform_checkov](../../scripts/prototype_v1/terraform_checkov.py), `isolated_copy`, `validate_terraform`, `scan_checkov` |
| Parse/identity | Checkov JSON → tất cả failed findings; duplicate không phân biệt được phải lỗi | [normalization_identity](../../scripts/prototype_v1/normalization_identity.py), `parse_failed_findings`, `assign_finding_ids` |
| Feature adapter | 10 rules → feature vector hoặc explicit unscorable; modules/relationships ngoài support không được suy đoán | [feature_adapter](../../scripts/prototype_v1/feature_adapter.py), `extract_features_for_finding` |
| Predict/rank | Frozen feature contract → finite RF score; expected rank giữ ties, IDs chỉ phục vụ presentation | Runner `_score`; [ranking](../../scripts/prototype_v1/ranking_gate_schema.py), `rank_supported` |
| Gate/output | Complete+zero failed PASS0; complete+any failed REVIEW10; execution failure ERROR20; JSON và sidecar exclusive write | `gate_status`, `validate_output`, runner `write_exclusive`, `verify_output_package` |

`KNOWN_LIMITATION`: adapter trả trace nhưng runner không persist toàn bộ `feature_evidence` d009-v1 như research CSV. Operational JSON có context_features, source references và model provenance; không nên gọi nó là đầy đủ research Evidence v1 acceptance cho input tùy ý.

## Traced finding thật: VPC thiếu flow log trong P4V1-S001

Khóa xuyên research artifacts:

```text
finding_id = 4cbd8fac538d3c0943212e9afbadfd77ca45011443845a9bac09b5e6e84581c7
candidate/artifact = simple__gpt-5__aws-tf-005
family/source task = aws-tf-005
contextual scenario = P4V1-S001
check_id = CKV2_AWS_11
resource = aws_vpc.main
```

1. **Terraform**: [main.tf](../../dataset/main/corpus/geniac_tier_a/simple__gpt-5__aws-tf-005/main.tf), lines 47–56, khai báo `aws_vpc.main`, CIDR `10.0.0.0/16`, DNS flags/tags. SHA-256 source `95322f4db8b5033c4f98bcc98d023db14605187ab6231f7fd83c2841a73f869a`.
2. **Checkov**: [raw JSON](../../results/security_scans/checkov/geniac_tier_a/raw/simple__gpt-5__aws-tf-005.json) và [normalized CSV](../../dataset/main/findings/geniac_tier_a_checkov.csv): FAILED, Checkov 3.3.17, `evaluated_keys=["resource_type","networking"]`; raw scanner severity trống. Candidate scan có 16 failed và 16 passed, parsing_errors=0. Raw file hiện có local; immutable archive retrieval vẫn là limitation provenance.
3. **Identity**: normalizer hash chuỗi nối `candidate_id|check_id|resource|file_path|file_line_range`; không join bằng resource name đơn độc. `artifact_resource_id` hash candidate+resource là khóa khác. D-013 đưa source task thành `family_id`; scenario cũ giữ ở `source_scenario_id`.
4. **Feature**: dòng cùng ID trong [features_v1.csv](../../results/main_context_features/features_v1.csv) có `resource_role=network`, `logging_missing=yes`, bảy feature còn lại `not_applicable`. Evidence dùng `affected_vpc_flow_log_inventory`, version `d009-vpc-flow-log-inventory-v1`: affected VPC xác định, candidate inventory không có flow-log declarations/module ambiguity, source SHA/refs có thật. Đây là **absence trong candidate scope**, không chỉ “Checkov FAILED”, cũng không kết luận deployed VPC không có logging.
5. **Context/annotation**: [benchmark](../../results/main_benchmark/benchmark_v1.csv) gán CTX02 = dev/low/high. [annotation](../../results/main_annotation/annotation_v1.csv) cho `human_rank=4` trong N=4, confidence high; rationale ưu tiên direct network findings trước mất visibility/detection/forensics. Đây là nhãn adjudicated, không phải label suy từ scanner severity.
6. **Target**: relevance=0; `y=(4-4)/(4-1)=0`. Human rank, relevance và y có ba vai trò khác nhau.
7. **Scores**: [M1](../../results/main_baselines/severity_baseline_v1_scores.csv) MEDIUM→2; [M2](../../results/main_baselines/contextual_baseline_v1_scores.csv) primary=0.525 (`S=.5,T=1,M=0`); [OOF](../../results/main_ml/random_forest_v1_oof_scores.csv) fold4, M3=`0.013178471546572854`, M4=`0.010048642058068448`. RF này được fit ngoài family aws-tf-005, không phải full-data model.
8. **Evaluation là của scenario**, không phải NDCG của riêng dòng: P4V1-S001 gồm hai CKV_AWS_130, một CKV_AWS_382 và finding này. M1 mọi score tied; NDCG@3=`0.6238888853635176`, Spearman undefined. M2 primary NDCG@3=`0.44148147208049127`; M3/M4=`0.9860606099064656`, Spearman=`0.9486832980505139`. N=4 nên NDCG@5 không eligible. Nguồn: [M1 metrics](../../results/main_baselines/severity_baseline_v1_scenario_metrics.csv), [M2 metrics](../../results/main_baselines/contextual_baseline_v1_scenario_metrics.csv), [RF metrics](../../results/main_ml/random_forest_v1_scenario_metrics.csv).

Không ép finding này đi vào D-040 gate: demo dùng fixture và namespace operational riêng. [Chương 04](04_PROTOTYPE_GATE_AND_REPRODUCTION.md) trace case gate có evidence tương ứng.

## Bốn trạng thái thường bị nhầm

| Trạng thái | Research path | Operational path |
|---|---|---|
| Supported | Rule/construct trong approved extraction scope | Rule trong 10-rule support và extract thành công thì có score |
| Unsupported | Ngoài scope được giữ ở raw corpus, không lén đổi scope | `UNSUPPORTED_RULE`; giữ visible, score/rank null |
| Unscorable | Source/parser failure phải báo rõ, không thành unknown | Supported rule nhưng extraction không hoàn tất: `UNSCORABLE_FEATURE_EXTRACTION`; không score |
| Unknown / NA | Applicable nhưng thiếu static proof / không applicable theo matrix | Là categorical feature values hợp lệ nếu contract cho phép; không mặc nhiên unscorable |

Gate có failed unsupported hoặc unscorable vẫn REVIEW; lỗi scanner/model/provenance toàn run là ERROR. ML score không quyết định PASS/REVIEW bằng threshold.
